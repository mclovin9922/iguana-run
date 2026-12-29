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
var danger := 0.0
var dive := false          # a toggle: down until you say otherwise
var roll := false
var flash := 0.0           # lightning
var look_id := -1
var look_p := Vector2.ZERO
var can_roll := false      # someone is close enough to pull over us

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

func reset() -> void: look_id = -1; held.clear(); stick_id = -1; stick = Vector2.ZERO; taps = 0; dive = false; roll = false; can_roll = false
func ended() -> void: look_id = -1; held.clear(); stick = Vector2.ZERO; stick_id = -1
func kick() -> void: kick_t = 1.0; kicks += 1.0

# Layout, in canvas units -------------------------------------------------
func size() -> Vector2: return get_viewport().get_visible_rect().size
func safe() -> Rect2:
	var s := size(); var w := Vector2(DisplayServer.window_get_size()); var a := DisplayServer.get_display_safe_area()
	if main.demo.has("notch"): return Rect2(Vector2(62, 14), s - Vector2(124, 38))      # an iPhone's edges, for checking the layout
	if not OS.has_feature("mobile") or w.x <= 0: return Rect2(Vector2(22, 18), s - Vector2(44, 36))
	var k := s / w; var r := Rect2(Vector2(a.position) * k, Vector2(a.size) * k).intersection(Rect2(Vector2.ZERO, s))
	return r.grow_individual(-14, -12, -14, -12)
## Two bars in the corner while you play: everything stops, and from there you can leave.
func hold_box() -> Array: var r := safe(); return [Vector2(r.end.x - 34, r.position.y + 34), 30.0]
func choices() -> Array:
	var s := size(); var w := 340.0; return range(3).map(func(k): return Rect2((s.x - w) / 2, s.y * .36 + k * 94.0, w, 78))
func home_box() -> Rect2: var b := cta(); return Rect2(b.end.x + (106 if main.film.offer() else 12), b.position.y, 82, 82)
func buttons() -> Dictionary:
	var r := safe(); var c := r.end
	return {roll = [c + Vector2(-214, -196), 56.0], sprint = [c + Vector2(-88, -96), 72.0], leap = [c + Vector2(-222, -62), 52.0], dig = [c + Vector2(-78, -238), 54.0], back = [c + Vector2(-60, -356), 42.0], spit = [c + Vector2(-196, -318), 44.0]}
func wings() -> Dictionary:
	var c := safe().end; return {fold = [c + Vector2(-90, -98), 74.0], flap = [c + Vector2(-86, -252), 58.0], back = [c + Vector2(-60, -374), 42.0]}
## For now: where to play, and which one to be. The real main screen comes later.
func sides() -> Array:
	if not main.map.hawk: return []
	var b := cta(); if main.map.lobby: var t := (b.size.x - 16) / 3; return range(3).map(func(k): return Rect2(b.position + Vector2(k * (t + 8), -82), Vector2(t, 64)))
	var w := (b.size.x - 12) / 2; return [Rect2(b.position - Vector2(0, 82), Vector2(w, 64)), Rect2(b.position + Vector2(w + 12, -82), Vector2(w, 64))]
func places() -> Array:
	var b := cta(); var n: int = main.maps.size(); var w := (b.size.x - 8.0 * (n - 1)) / n; var y := b.position.y - (82.0 if not main.map.hawk else 146.0)
	return range(n).map(func(k): return Rect2(b.position.x + k * (w + 8), y + 10, w, 50))
func _pick_side(p: Vector2) -> bool:
	for k in sides().size():
		if sides()[k].has_point(p):
			if main.map.lobby: Save.role = k
			else: Save.hawk = k == 1
			Save.store(); return true
	if main.maps.size() > 1:
		for k in places().size(): if places()[k].has_point(p): main.change_map(main.maps[k].id); return true
	return false
func share_box() -> Rect2: var b := cta(); return Rect2(b.end.x + 12, b.position.y, 82, 82)
func stick_home() -> Vector2: return Vector2(safe().position.x + 118, safe().end.y - 118)
func cta() -> Rect2:
	var s := size(); var w := 320.0
	return Rect2(Vector2(safe().position.x + 30, safe().end.y - 112), Vector2(w, 82))

func _input(e: InputEvent) -> void:
	if main.sim == null: return
	if e is InputEventScreenTouch or e is InputEventMouseButton:
		if e is InputEventMouseButton and (e.device == InputEvent.DEVICE_ID_EMULATION or e.button_index != MOUSE_BUTTON_LEFT): return
		var i: int = e.index if e is InputEventScreenTouch else 99
		var p: Vector2 = e.position
		if e.pressed: _down(i, p)
		else:
			if i == stick_id: stick_id = -1; stick = Vector2.ZERO
			if i == look_id: look_id = -1
			held.erase(i)
	elif e is InputEventScreenDrag: _drag(e.index, e.position)
	elif e is InputEventMouseMotion and e.device != InputEvent.DEVICE_ID_EMULATION: _drag(99, e.position)
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.keycode in [KEY_ESCAPE, KEY_P]: main.hold(not main.held)
		elif main.held: return
		elif e.keycode in [KEY_SPACE, KEY_ENTER]:
			if credits: credits = false
			elif main.film.busy: return
			elif main.g == main.G.MENU or main.g >= main.G.DEAD and main.since > READY: main.play()
			else: taps += 1; leap = true
		elif e.keycode == KEY_E: roll = true
		elif e.keycode in [KEY_F, KEY_C] and main.me and main.me.st == MatchSim.S.SWIM: dive = not dive

func _drag(i: int, p: Vector2) -> void:
	if i == look_id: main.rig.drag(p - look_p, minf(size().x, size().y)); look_p = p; return
	if i != stick_id: return
	stick = (p - stick_o) / 62.0
	if stick.length() > 1.0: stick_o = p - stick.normalized() * 62.0; stick = stick.normalized()

func _down(i: int, p: Vector2) -> void:
	if main.held:
		for k in 3: if choices()[k].has_point(p): [main.hold.bind(false), main.play, main.leave][k].call()
		return
	if main.g in [main.G.DIG, main.G.PLAY] and p.distance_to(hold_box()[0]) < hold_box()[1] * 1.5: main.hold(true); return
	match main.g:
		main.G.MENU:
			if credits: credits = false; main.since = 0
			elif credit_box().has_point(p): credits = true
			elif gore_box().has_point(p): Save.gore = not Save.gore; Save.store(); main.since = 0
			elif _pick_side(p): main.since = 0
			elif main.since > .3: main.play()
		main.G.DEAD, main.G.WON, main.G.FED:
			if main.film.busy or main.since < READY: return
			if main.film.offer() and share_box().grow(6).has_point(p): main.film.ask()
			elif home_box().grow(6).has_point(p): main.leave()
			elif cta().grow(12).has_point(p): main.play()
			elif main.replay.on: main.film.want = false; main.replay.stop(); main.film.heard()
			elif _pick_side(p): return
		main.G.DIG: taps += 1
		main.G.PLAY when main.bird:
			var b := wings()
			for k in b: if p.distance_to(b[k][0]) < b[k][1] * 1.22: held[i] = k; return
			if p.x < size().x * .5 and stick_id < 0: stick_id = i; stick_o = p; stick = Vector2.ZERO
			elif p.x >= size().x * .5 and look_id < 0: look_id = i; look_p = p
		main.G.PLAY:
			if main.sim.tapping(main.me): taps += 1; return
			var b := buttons()
			for k in b:
				if k == "roll" and not can_roll or k == "spit" and not main.sim.sneezes: continue
				if p.distance_to(b[k][0]) < b[k][1] * 1.22:
					held[i] = k; if k == "leap": leap = true
					elif k == "roll": roll = true
					elif k == "dig" and main.me.st == MatchSim.S.SWIM: dive = not dive
					return
			if p.x < size().x * .5 and stick_id < 0: stick_id = i; stick_o = p; stick = Vector2.ZERO
			elif p.x >= size().x * .5 and look_id < 0: look_id = i; look_p = p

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

## The same for a hawk: the stick turns it, and tips a dive steeper or shallower.
func fly(i: MatchSim.Inp) -> void:
	var v := Vector2(stick.x, -stick.y)
	var kx := float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
	var ky := float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)) - float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))
	if kx or ky: v = Vector2(kx, ky)
	var x := maxf(absf(v.x) - .10, 0.0) / .90; i.move = Vector2(signf(v.x) * pow(x, 1.35), clampf(v.y, -1, 1) if absf(v.y) > .2 else 0.0)
	i.dive = down("fold") or Input.is_key_pressed(KEY_SPACE); i.sprint = down("flap") or Input.is_key_pressed(KEY_SHIFT)
	main.rig.looking = look_id >= 0; main.rig.behind = down("back") or Input.is_key_pressed(KEY_Q); taps = 0; leap = false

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
	main.rig.looking = look_id >= 0; main.rig.behind = main.g == main.G.PLAY and (down("back") or Input.is_key_pressed(KEY_Q))
	i.sprint = down("sprint") or Input.is_key_pressed(KEY_SHIFT); i.use = down("roll") or Input.is_key_pressed(KEY_E)
	var st := down("dig") or Input.is_key_pressed(KEY_F) or Input.is_key_pressed(KEY_C)
	var swim: bool = main.me.st == MatchSim.S.SWIM
	if main.me.st == MatchSim.S.RUN: dive = false
	i.spit = st and main.sim.spare != "" or main.sim.sneezes and (down("spit") or Input.is_key_pressed(KEY_R)); i.dig = st and not swim and main.sim.spare == ""; i.dive = dive
	if leap: i.leap = true; leap = false
	if roll: i.roll = true; roll = false
	if taps > 0 and not i.mash: i.mash = true; taps -= 1; if main.sim.tapping(main.me): main.tapped()
	taps = mini(taps, 3)

func _process(dt: float) -> void:
	if main.sim == null or main.world == null: return
	kick_t = maxf(0, kick_t - dt * 6)
	var me: MatchSim.Runner = main.me; var digging: bool = main.g == main.G.DIG or main.g == main.G.PLAY and main.since < .30 and main.fresh
	gap = lerpf(gap, me.bury if me and main.g == main.G.PLAY and me.st == MatchSim.S.RUN else 0.0, 1.0 - exp(-dt * 16.0))
	dig.visible = digging or gap > .02
	var m: ShaderMaterial = dig.material; m.set_shader_parameter("slit", 0.0 if digging else gap)
	if gap > .02 and main.me: var c: Color = main.world.dust(main.me.pos); var f := Fx.SAND; m.set_shader_parameter("soil", Vector3(c.r / f.r, c.g / f.g, c.b / f.b))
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
	can_roll = me != null and main.g == main.G.PLAY and main.sim.can_trick(me)
	pad.queue_redraw()

# Painting ----------------------------------------------------------------
func txt(c: Control, f: Font, s: String, p: Vector2, sz: int, col := INK, al := 0) -> void:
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
	if main.film.busy: _filming(c, s); return
	if main.held: _stopped(c, s); return
	if main.replay.on: _again(c, s); return
	match main.g:
		main.G.MENU: _title(c, s, r)
		main.G.DIG:
			_hold_icon(c); _finger(c, Vector2(s.x / 2, s.y * .80))
		main.G.PLAY when main.bird: _fly(c, s, r); _hold_icon(c)
		main.G.PLAY: _play(c, s, r); _hold_icon(c)
		main.G.FED: _fed(c, s, r)
		_: _end(c, s, r)

var credits := false
func credit_box() -> Rect2:
	var r := safe(); return Rect2(r.end.x - 150, r.position.y, 150, 64)

func gore_box() -> Rect2: return Rect2(safe().position, Vector2(170, 64))

## Names the licences ask for, inside the app itself.
func _credits(c: Control, s: Vector2, r: Rect2) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, s), Color(.05, .035, .025, .94)); var y := r.position.y + 46; var x := r.position.x + 20; var w := r.size.x - 40
	txt(c, big, "CREDITS", Vector2(x, y), 46, INK, 0); y += 34
	for l in ["Iguana rebuilt from the scan “Spiny-tailed Iguana” by RISDNaturelab, and bow hunter from “Cult Member” by DivyeSh.PanchAl. Both from sketchfab.com under CC BY 4.0 (creativecommons.org/licenses/by/4.0), and both modified.",
			"Resort: “Somali Cat Animated” by DreamNoms, “Man Woman Walk” by iko.gazette, “Parasol” by kceefer2006, “Sun lounger 3D” by rodestrela, “Lobster” by Ant Gregory (MrRat), “ATOM RPG Low-poly broom” by KIFIR. Boneyard: “Horse Skeleton” by diegoluga, “Skeleton - North Atlantic Right Whale” by technoscience3d, “Old Tomb Stone” by myvirtualworld. From sketchfab.com under CC BY 4.0, all modified.",
			"Shark and moray scans by ffishAsia and floraZia (CC0). Sky, sand, rocks and driftwood by Poly Haven (CC0). Voices are real people on Freesound (CC0). Music made with ACE-Step 1.5.",
			"Font: Saira Condensed, SIL Open Font License 1.1.", "Made with Godot Engine. " + Engine.get_license_text().replace("\n\n", " ¶ ").replace("\n", " ").replace(" ¶ ", "  ")]:
		var z := 13 if l.begins_with("Made") else 20
		c.draw_multiline_string(med, Vector2(x, y + z), l, HORIZONTAL_ALIGNMENT_LEFT, w, z, -1, Color(INK, .9)); y += med.get_multiline_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, w, z).y + 14
	txt(c, med, "tap to close", Vector2(r.end.x - 20, r.position.y + 40), 20, Color(INK, .7), 2)

func _title(c: Control, s: Vector2, r: Rect2) -> void:
	if credits: _credits(c, s, r); return
	txt(c, med, "GORE  " + ("FULL" if Save.gore else "LOW"), gore_box().get_center() + Vector2(0, 8), 20, Color(INK, .75), 1)
	txt(c, med, "CREDITS", credit_box().get_center() + Vector2(0, 8), 20, Color(INK, .75), 1)
	var sz := 122; var x := r.position.x + 28; var al := 0
	var y := r.position.y + 128
	txt(c, big, "IGUANA", Vector2(x, y), sz, INK, al); txt(c, big, "RUN", Vector2(x, y + sz * .82), sz, INK, al)
	txt(c, med, main.map.line, Vector2(x + 4 * (1 - al), y + sz * .82 + 48), 30, INK, al)
	_sides(c); _button(c, "PLAY" if main.map.lobby else "HUNT" if hunts() else "HATCH", cta())

func _button(c: Control, s: String, b: Rect2) -> void:
	var sb := StyleBoxFlat.new(); sb.bg_color = HOT; sb.set_corner_radius_all(4); c.draw_style_box(sb, b)
	var w := big.get_string_size(s, 0, -1, 46).x; c.draw_string(big, b.get_center() + Vector2(-w / 2, 16), s, 0, -1, 46, Color(.10, .03, .01))

func _sides(c: Control) -> void:
	var s := sides()
	for k in s.size(): _choice(c, s[k], ["ANY", "LIZARD", "HAWK"][k] if main.map.lobby else ["LIZARD", "HAWK"][k], Save.role == k if main.map.lobby else Save.hawk == (k == 1), 27 if main.map.lobby else 32)
	if main.maps.size() > 1: for k in places().size(): _choice(c, places()[k], main.maps[k].title, main.maps[k] == main.map, 19)

func _choice(c: Control, b: Rect2, t: String, on: bool, z: int) -> void:
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(INK, .92) if on else Color(0, 0, 0, .34); sb.set_corner_radius_all(4); c.draw_style_box(sb, b)
	var w := big.get_string_size(t, 0, -1, z).x; c.draw_string(big, b.get_center() + Vector2(-w / 2, z * .35), t, 0, -1, z, Color(.10, .05, .02) if on else Color(INK, .8))

func _stopped(c: Control, s: Vector2) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, s), Color(.04, .025, .015, .66)); txt(c, big, "PAUSED", Vector2(s.x / 2, s.y * .27), 84, INK, 1)
	_button(c, "KEEP GOING", choices()[0])
	for k in [1, 2]: _choice(c, choices()[k], ["START AGAIN", "MAIN MENU"][k - 1], false, 36)

func _hold_icon(c: Control) -> void:
	var b := hold_box(); var p: Vector2 = b[0]; c.draw_circle(p, b[1], Color(0, 0, 0, .22)); c.draw_arc(p, b[1], 0, TAU, 48, Color(INK, .22), 1.5, true)
	for x in [-7, 7]: c.draw_line(p + Vector2(x, -10), p + Vector2(x, 10), Color(INK, .85), 6, true)

## A little house: back to the title.
func _home(c: Control) -> void:
	var b := home_box(); var p := b.get_center(); var sb := StyleBoxFlat.new(); sb.bg_color = Color(0, 0, 0, .45); sb.set_corner_radius_all(4); c.draw_style_box(sb, b)
	c.draw_polyline(PackedVector2Array([p + Vector2(-24, 0), p + Vector2(0, -22), p + Vector2(24, 0)]), INK, 4, true); c.draw_polyline(PackedVector2Array([p + Vector2(-16, -4), p + Vector2(-16, 20), p + Vector2(-5, 20), p + Vector2(-5, 6), p + Vector2(5, 6), p + Vector2(5, 20), p + Vector2(16, 20), p + Vector2(16, -4)]), INK, 4, true)

## Over a replay: black bars, and the way out.
func _again(c: Control, s: Vector2) -> void:
	var h := s.y * .09; c.draw_rect(Rect2(0, 0, s.x, h), Color.BLACK); c.draw_rect(Rect2(0, s.y - h, s.x, h), Color.BLACK)
	_button(c, _go(), cta()); _home(c); if main.film.offer(): _share(c)

func hunts() -> bool: return Save.hawk and main.map.hawk
func _go() -> String: return "PLAY AGAIN" if main.map.lobby else "HUNT AGAIN" if hunts() else "HATCH AGAIN"

## A box with an arrow leaving it, as on every phone.
func _share(c: Control) -> void:
	var b := share_box(); var p := b.get_center(); var on: bool = main.film.want; var sb := StyleBoxFlat.new(); sb.bg_color = Color(INK, .92) if on else Color(0, 0, 0, .45); sb.set_corner_radius_all(4); c.draw_style_box(sb, b); var k := Color(.10, .05, .02) if on else INK
	c.draw_polyline(PackedVector2Array([p + Vector2(-8, -5), p + Vector2(-17, -5), p + Vector2(-17, 22), p + Vector2(17, 22), p + Vector2(17, -5), p + Vector2(8, -5)]), k, 4, true)
	c.draw_line(p + Vector2(0, 10), p + Vector2(0, -22), k, 4, true); c.draw_polyline(PackedVector2Array([p + Vector2(-9, -14), p + Vector2(0, -24), p + Vector2(9, -14)]), k, 4, true)

func _filming(c: Control, s: Vector2) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, s), Color(.03, .02, .015)); var f: Film = main.film; var w := minf(s.x, s.y * 1.6) * .92; var b := Rect2((s - Vector2(w, w * .5625)) / 2, Vector2(w, w * .5625))
	if f.vp and f.done > 0: c.draw_texture_rect(f.vp.get_texture(), b, false)
	ring(c, Vector2(s.x / 2, b.end.y + 52), 24, f.done, INK)

## Flying: a stick, a dive, a wingbeat and a look behind. No words, no numbers.
func _fly(c: Control, s: Vector2, r: Rect2) -> void:
	if main.sim.goal.strip: _strip(c, s, r.position, null, main.sim.goal.along_at(main.bird.pos))
	var q: MatchSim.Pred = main.bird; var b := wings(); var home := stick_o if stick_id >= 0 else stick_home()
	c.draw_circle(home, 62, Color(0, 0, 0, .10)); c.draw_arc(home, 62, 0, TAU, 64, Color(INK, .28), 1.5, true); c.draw_circle(home + stick * 46, 24, Color(INK, .60 if stick_id >= 0 else .28))
	var climb: bool = q.st == 4 and q.target and q.target.st == MatchSim.S.HELD; var pulse := .5 + .5 * sin(Time.get_ticks_msec() * .012)
	for k in ["fold", "flap"]:
		var p: Vector2 = b[k][0]; var R: float = b[k][1]; var on: bool = down(k) or (main.bird.input.dive if k == "fold" else main.bird.input.sprint); var ink := Color(INK, .95 if on else .75)
		c.draw_circle(p, R, Color(HOT, .34 + .2 * pulse) if climb and k == "flap" else Color(1, .97, .9, .22) if on else Color(0, 0, 0, .16)); c.draw_arc(p, R, 0, TAU, 64, Color(INK, .8 if climb and k == "flap" else .22), 1.5, true)
		var w := R * .52; var up := -1.0 if k == "flap" else 1.0      # wings lifted over an arrow up, or swept back over an arrow down
		c.draw_polyline(PackedVector2Array([p + Vector2(-w, -w * .15 * up), p + Vector2(-w * .5, -w * .62), p + Vector2(0, -w * .12), p + Vector2(w * .5, -w * .62), p + Vector2(w, -w * .15 * up)]), ink, 5, true)
		var t := p + Vector2(0, w * .50); c.draw_colored_polygon(PackedVector2Array([t + Vector2(0, 15 * up), t + Vector2(-15, -8 * up), t + Vector2(15, -8 * up)]), ink)
	_back_icon(c, b.back, down("back"))
	for p in main.sim.bird_foes(q): if not main._in_view(p): _edge(c, s, p - q.pos, .9)
	for m in main.sim.guns: if m.st == 1 and m.bird == q: _star(c, s, m.pos + Gunner.UP, 1.0 - m.t / (Tune.GUN_ARROW_AIMS if m.bow else Tune.GUN_AIMS))

func _fed(c: Control, s: Vector2, r: Rect2) -> void:
	var n: int = main.bird.body.eaten; var k := clampf(main.since * 5.0, 0, 1); var x := r.position.x + 30; var al := 0; var y := r.position.y + 120; var top: bool = n > main.most_was
	var b: HawkBody = main.bird.body; var dead := b.killer >= 0
	txt(c, big, "%d EATEN" % n, Vector2(x, y), 104, Color(INK, k), al)
	if main.sim.birds.size() > 1: txt(c, big, ("SHOT DOWN" if b.killer == MatchSim.K.ARROW else "TAKEN BY THE SEA") if dead else "#%d of %d" % [main.sim.bird_place(main.bird), main.sim.birds.size()], Vector2(x, y + 122), 44, Color(Color(1, .45, .32) if dead else Color(1, .82, .48), k), al); _boards(c, s, r, k)
	txt(c, med, "new best" if top else "best %d" % main.most_was, Vector2(x, y + 66), 42, Color(Color(1, .82, .48) if top else INK, k), al)
	if main.since > READY: _sides(c); _button(c, _go(), cta()); _home(c); if main.film.offer(): _share(c)

## Everyone in the match: the lizards by how far they got, the birds by what they ate.
func _boards(c: Control, s: Vector2, r: Rect2, k: float) -> void:
	var sim: MatchSim = main.sim; var L := sim.runners.duplicate(); var at := {}
	for o in L: at[o.id] = sim.goal.place(sim, o)
	L.sort_custom(func(a, b): return at[a.id] < at[b.id])
	var B := sim.birds.duplicate(); B.sort_custom(func(a, b): return a.body.eaten > b.body.eaten or a.body.eaten == b.body.eaten and a.id < b.id)
	var w := 292.0; var x := r.end.x - w * 2 - 44.0; var y := r.position.y + 30.0
	var rows := []; for o in L: rows.append([at[o.id], o.name, ("HOME" if o.st == MatchSim.S.DONE else sim.goal.say(sim.goal.score(sim, o))), o == main.me, o.st == MatchSim.S.DEAD])
	_board(c, Rect2(x, y, w, 0), "LIZARDS", rows, k)
	rows = []; for q in B: rows.append([sim.bird_place(q), q.body.name, "%d eaten" % q.body.eaten, q == main.bird, q.st == 10])
	_board(c, Rect2(x + w + 24, y, w, 0), "BIRDS", rows, k)

## The first few, and you wherever you came. Those who died are dimmed.
func _board(c: Control, b: Rect2, t: String, rows: Array, k: float) -> void:
	const H := 34.0; const N := 8
	var show := rows.slice(0, N); var mine := -1
	for i in rows.size(): if rows[i][3]: mine = i
	if mine >= N: show[N - 1] = rows[mine]
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(.04, .025, .015, .62 * k); sb.set_corner_radius_all(4); c.draw_style_box(sb, Rect2(b.position, Vector2(b.size.x, 52 + H * show.size() + 10)))
	txt(c, big, t, b.position + Vector2(16, 38), 30, Color(1, .82, .48, k), 0); var y := b.position.y + 52
	for i in show.size():
		var q: Array = show[i]; var col := Color(.10, .03, .01, k) if q[3] else Color(INK, k * (.5 if q[4] else .95))
		if q[3]: c.draw_rect(Rect2(b.position.x + 6, y + 1, b.size.x - 12, H - 3), Color(HOT, k))
		if mine >= N and i == N - 1: c.draw_line(Vector2(b.position.x + 16, y - 1), Vector2(b.end.x - 16, y - 1), Color(INK, .3 * k), 1)
		txt(c, med, str(q[0]), Vector2(b.position.x + 16, y + 24), 23, col, 0); txt(c, med, q[1], Vector2(b.position.x + 60, y + 24), 23, col, 0); txt(c, med, q[2], Vector2(b.end.x - 16, y + 24), 23, col, 2); y += H

func _strip(c: Control, s: Vector2, L: Vector2, me: MatchSim.Runner, at: float) -> void:
	# Course strip: every runner as a tick between nest and rock
	var bw := minf(s.x * .40, 480.0); var bx := (s.x - bw) / 2; var by := L.y + 22.0
	var goal: Goal = main.sim.goal; var from := 0.0
	for q in goal.strip: c.draw_line(Vector2(bx + bw * from, by), Vector2(bx + bw * q[0], by), q[1], 3); from = q[0]
	for o in main.sim.runners:
		if o.st == MatchSim.S.DEAD or o == me: continue
		var u: float = goal.along(o); c.draw_line(Vector2(bx + bw * u, by - 5), Vector2(bx + bw * u, by + 5), Color(1, 1, 1, .34), 1.2)
	var mu := at; c.draw_circle(Vector2(bx + bw * mu, by), 7, Color(.1, .04, .02, .7)); c.draw_circle(Vector2(bx + bw * mu, by), 5, HOT)

func _play(c: Control, s: Vector2, r: Rect2) -> void:
	var me: MatchSim.Runner = main.me; var L := r.position
	if main.sim.goal.strip: _strip(c, s, L, me, main.sim.goal.along(me))
	if me.st == MatchSim.S.HELD:      # the lizard shows how the fight is going; only a first-timer gets the finger
		if me.novice and me.grabs == 1: _finger(c, Vector2(s.x * .79, s.y * .62))
		return
	if main.sim.tapping(me):
		if me.novice: _finger(c, Vector2(s.x * .79, s.y * .62))
		return
	if main.sim.blinded(me) > 0: _salt(c, s, main.sim.blinded(me))
	_threats(c, s, me); _glint(c, s, me)
	# Controls
	var home := stick_o if stick_id >= 0 else stick_home()
	c.draw_circle(home, 62, Color(0, 0, 0, .10)); c.draw_arc(home, 62, 0, TAU, 64, Color(INK, .28), 1.5, true); c.draw_circle(home + stick * 46, 24, Color(INK, .60 if stick_id >= 0 else .28))
	var swim := me.st == MatchSim.S.SWIM; var b := buttons()
	_ctl(c, b.sprint, "SPRINT", down("sprint"), 0.0, INK)
	if me.side == 1:                # a snake springs, and goes down holes
		if main.sim.way_down(me) >= 0 or main.sim.peek(me) != Vector3.INF: _hole_icon(c, b.leap)
		if can_roll or main.sim.wound(me) > 0: _fang_icon(c, b.roll, main.sim.wound(me))
		_back_icon(c, b.back, down("back")); return
	if main.sim.sneezes: _sneeze_icon(c, b.spit, main.sim.can_spare(me))
	_ctl(c, b.leap, "LEAP" if not swim else "DART", me.leap > 0, 1.0 - me.cool / Tune.LEAP_COOLDOWN, INK)
	if can_roll: _roll_icon(c, b.roll)
	_back_icon(c, b.back, down("back"))
	if main.sim.save_me(me): var u := .5 + .5 * sin(Time.get_ticks_msec() * .03); c.draw_circle(b.leap[0], b.leap[1] * (1.0 + .12 * u), Color(HOT, .55 + .35 * u)); _finger(c, b.leap[0])
	if main.sim.spare == "none": return
	if main.sim.spare == "sneeze": _sneeze_icon(c, b.dig, main.sim.can_spare(me)); return
	_ctl(c, b.dig, ("SURFACE" if dive else "DIVE") if swim else "DIG", dive if swim else down("dig"), me.breath if swim else 0.0, Color(.40, .90, .86) if swim else Color(INK, .6))

func _ctl(c: Control, b: Array, s: String, on: bool, k: float, col: Color) -> void:
	c.draw_circle(b[0], b[1], Color(1, .97, .9, .22) if on else Color(0, 0, 0, .16)); c.draw_arc(b[0], b[1], 0, TAU, 64, Color(INK, .22), 1.5, true)
	if k > .01: c.draw_arc(b[0], b[1], -PI / 2, -PI / 2 + TAU * minf(k, 1.0), 64, Color(col, .9 if k < 1.0 else .5), 3, true)
	var sz := 22 if b[1] > 60 else 18; txt(c, big, s, b[0] + Vector2(0, sz * .35), sz, Color(INK, .88), 1)

## Which way it is coming from. No words: listen, and look.
func _threats(c: Control, s: Vector2, me: MatchSim.Runner) -> void:
	for q in main.sim.threats(me):
		if q.kind == MatchSim.K.HAWK and q.st == 1 or q.kind == MatchSim.K.SNAKE and q.st == 7: continue      # look up, or listen
		if q == main.rig.owner and main.rig.frame > .5 and main.rig.taken() < .5 and main.rig.fits: continue      # it is in the picture
		_edge(c, s, q.pos - me.pos, .9)
func _edge(c: Control, s: Vector2, way: Vector3, k: float) -> void:
	var d := way.rotated(Vector3.UP, -main.cam_yaw); var a := Vector2(d.x, d.z).normalized()
	var p := s * .5 + a * Vector2(s.x * .40, s.y * .37); var n := a.orthogonal()
	c.draw_colored_polygon(PackedVector2Array([p + a * 17, p - a * 8 + n * 15, p - a * 2, p - a * 8 - n * 15]), Color(HOT, k))

## Sun off the bow, when the arrow is meant for you or someone beside you. If he is
## out of view the light comes in from that edge.
func _glint(c: Control, s: Vector2, me: MatchSim.Runner) -> void:
	var h: MatchSim.Hunter = main.sim.hunter
	if h.st != 1 or h.aim.distance_to(me.pos) > 14.0: return
	_star(c, s, main.world.bow(), 1.0 - h.t / Tune.DRAW_SECONDS)

func _star(c: Control, s: Vector2, at: Vector3, u: float) -> void:
	var q: Vector2 = main.cam.unproject_position(at); var d: Vector3 = main.cam.global_transform.affine_inverse() * at
	if d.z > -.1 or not Rect2(Vector2.ZERO, s).has_point(q): q = Vector2(s.x if d.x > 0 else 0.0, clampf(s.y * .40 - d.y * 2.0, s.y * .22, s.y * .5))
	var k := clampf((.35 + .65 * absf(sin(u * 11.0))) * smoothstep(0.0, .12, u), 0, 1)
	for i in 12: c.draw_circle(q, 10.0 + i * 9.0 * k, Color(1.0, .95, .80, .075 * k), true, -1, true)
	for i in 4:
		var a := i * PI / 4 + .2; var l := (150.0 if i % 2 == 0 else 78.0) * k; var v := Vector2(cos(a), sin(a)); var n := v.orthogonal() * 4.0
		c.draw_colored_polygon(PackedVector2Array([q + v * l, q + n, q - v * l, q - n]), Color(1.0, .97, .88, .9 * k))

## A fingertip tapping, with rings going out from it.
func _finger(c: Control, p: Vector2) -> void:
	var t := fmod(Time.get_ticks_msec() * .0042, 1.0); var press := smoothstep(.0, .25, t) * smoothstep(1.0, .45, t); var ink := Color(INK, .95); var edge := Color(.05, .03, .02, .55)
	for k in 2: var u := fmod(t + .75 + k * .3, 1.0); c.draw_arc(p, 26 + u * 62, 0, TAU, 48, Color(INK, (1.0 - u) * .75), 5, true)
	var q := p + Vector2(6, 10 + (1.0 - press) * 22); var ax := Vector2(.32, .95).normalized()
	for w in [[7.0, edge], [0.0, ink]]:
		var g: float = w[0]; c.draw_line(q, q + ax * 74, w[1], 30 + g * 2, true); c.draw_circle(q, 15 + g, w[1], true, -1, true)
		for i in 3: var f := q + ax * (52 + i * 5) + Vector2(24 + i * 19, -4 + i * 5); c.draw_circle(f, 13 + g, w[1], true, -1, true); c.draw_line(f, f + ax * 34, w[1], 26 + g * 2, true)
		c.draw_circle(q + ax * 88 + Vector2(22, 0), 37 + g, w[1], true, -1, true); c.draw_line(q + ax * 62 + Vector2(-8, 0), q + ax * 48 + Vector2(-34, -4), w[1], 20 + g * 2, true); c.draw_circle(q + ax * 48 + Vector2(-34, -4), 10 + g, w[1], true, -1, true)
	c.draw_circle(q, 9, Color(1.0, .84, .72, .6 * press), true, -1, true)

## One lizard being pulled over another.
func _roll_icon(c: Control, b: Array) -> void:
	match main.sim.trick_of(main.me):
		"butt": _butt_icon(c, b); return
		"bite": _fang_icon(c, b, 0.0); return
		"push": _push_icon(c, b); return
		"grip": _grip_icon(c, b, true); return
		"drop": _grip_icon(c, b, false); return
	var p: Vector2 = b[0]; var R: float = b[1]; var pulse := .5 + .5 * sin(Time.get_ticks_msec() * .012)
	c.draw_circle(p, R, Color(HOT, .34 + .16 * pulse)); c.draw_arc(p, R, 0, TAU, 64, Color(INK, .8), 2.5, true)
	for k in 2:
		var o := p + Vector2(-2, 17 - k * 25); var col := Color(INK, .95 if k else .55); var f := 1.0 if k else -1.0      # the one on top is the right way up
		c.draw_line(o + Vector2(-15, 0), o + Vector2(13, 0), col, 12, true); c.draw_circle(o + Vector2(-15, 0), 6, col); c.draw_circle(o + Vector2(20, -2 * f), 7, col)
		c.draw_polyline(PackedVector2Array([o + Vector2(-16, 0), o + Vector2(-28, -2 * f), o + Vector2(-34, -7 * f)]), col, 4, true)
		for x in [-9, 9]: c.draw_line(o + Vector2(x, 4 * f), o + Vector2(x + 4, 11 * f), col, 4, true)
	c.draw_arc(p, R * .78, -2.5, -.55, 20, Color(INK, .95), 4, true); var t := p + Vector2(cos(-.55), sin(-.55)) * R * .78
	c.draw_colored_polygon(PackedVector2Array([t + Vector2(8, 9), t + Vector2(-9, 1), t + Vector2(6, -9)]), Color(INK, .95))

func _plate(c: Control, b: Array) -> void: c.draw_circle(b[0], b[1], Color(HOT, .36)); c.draw_arc(b[0], b[1], 0, TAU, 64, Color(INK, .8), 2.5, true)
## Open jaws; the further back they draw, the harder they will go in.
func _fang_icon(c: Control, b: Array, k: float) -> void:
	_plate(c, b); var p: Vector2 = b[0]; var col := Color(INK, .95); var g := lerpf(.30, .75, k)
	for s in [-1, 1]:
		var a := Vector2(1, 0).rotated(s * g); var n: Vector2 = a.orthogonal() * -s; var o := p + Vector2(-26, 0)
		c.draw_line(o, o + a * 52, col, 9, true); c.draw_circle(o, 7, col); for x in [28, 46]: c.draw_colored_polygon(PackedVector2Array([o + a * (x - 6) + n * 3, o + a * (x + 6) + n * 3, o + a * x + n * (17 if x > 30 else 12)]), col)
	if k > 0: c.draw_arc(p, b[1] - 5, -PI / 2, -PI / 2 + TAU * k, 48, Color(INK, .9), 4, true)
## A bone, going over a hole.
func _push_icon(c: Control, b: Array) -> void:
	_plate(c, b); var p: Vector2 = b[0]; var col := Color(INK, .95); c.draw_set_transform(p + Vector2(14, 14), 0, Vector2(1, .45)); c.draw_circle(Vector2.ZERO, 26, Color(0, 0, 0, .75)); c.draw_set_transform(Vector2.ZERO)
	var o := p + Vector2(-12, -8); c.draw_line(o + Vector2(-16, 6), o + Vector2(16, -6), col, 10, true); for s in [-1, 1]: for t in [-1, 1]: c.draw_circle(o + Vector2(18 * s, -7 * s) + Vector2(2, 6) * t, 7, col)
	c.draw_line(p + Vector2(-20, -30), p + Vector2(8, -30), col, 4, true); c.draw_colored_polygon(PackedVector2Array([p + Vector2(20, -30), p + Vector2(6, -39), p + Vector2(6, -21)]), col)
func _hole_icon(c: Control, b: Array) -> void:
	_plate(c, b); var p: Vector2 = b[0]; var col := Color(INK, .95); c.draw_set_transform(p + Vector2(0, 14), 0, Vector2(1, .42)); c.draw_circle(Vector2.ZERO, 32, Color(0, 0, 0, .8)); c.draw_arc(Vector2.ZERO, 32, 0, TAU, 48, col, 4, true); c.draw_set_transform(Vector2.ZERO)
	var up: bool = main.sim.peek(main.me) != Vector3.INF; var y := -1.0 if up else 1.0; var m := p + Vector2(0, -8); c.draw_line(m - Vector2(0, 16 * y), m + Vector2(0, 8 * y), col, 7, true); c.draw_colored_polygon(PackedVector2Array([m + Vector2(0, 22 * y), m + Vector2(-13, 5 * y), m + Vector2(13, 5 * y)]), col)

## Four toes round something, shut or open.
func _grip_icon(c: Control, b: Array, shut: bool) -> void:
	var p: Vector2 = b[0]; var R: float = b[1]; var col := Color(INK, .95); c.draw_circle(p, R, Color(HOT, .36 if shut else .16)); c.draw_arc(p, R, 0, TAU, 64, Color(INK, .8), 2.5, true)
	c.draw_line(p + Vector2(0, 32), p + Vector2(0, 14), col, 14, true); c.draw_circle(p + Vector2(0, 10), 12, col)
	for k in 4:
		var a := -PI / 2 + (k - 1.5) * (.62 if not shut else .50); var d := Vector2.from_angle(a); var q := p + Vector2(0, 8) + d * 24
		c.draw_line(p + Vector2(0, 8), q, col, 7, true); c.draw_line(q, q + d.rotated((.0 if not shut else -1.3 * signf(k - 1.5))) * 13, col, 5, true)

## Salt in the eyes: crusted over, clearing from the middle.
func _salt(c: Control, s: Vector2, k: float) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, s), Color(.93, .93, .90, .62 * smoothstep(0.0, .6, k)))
	for i in 46:
		var a := i * 2.399; var l := (.10 + .62 * fmod(i * .618, 1.0)); var q := s * .5 + Vector2(cos(a) * s.x, sin(a) * s.y) * l; c.draw_circle(q, (22.0 + 90.0 * fmod(i * .377, 1.0)) * smoothstep(-.1, .7, k + l * .5 - .25), Color(.97, .97, .95, .30 * smoothstep(0.0, .4, k)), true, -1, true)

## A snout, and what comes out of it.
func _sneeze_icon(c: Control, b: Array, ready: bool) -> void:
	var p: Vector2 = b[0]; var R: float = b[1]; var col := Color(INK, .95 if ready else .35); c.draw_circle(p, R, Color(0, 0, 0, .34 if ready else .20)); c.draw_arc(p, R, 0, TAU, 64, Color(INK, .22 if not ready else .8), 2.0, true)
	c.draw_colored_polygon(PackedVector2Array([p + Vector2(34, -12), p + Vector2(2, -14), p + Vector2(-12, -2), p + Vector2(-10, 8), p + Vector2(4, 13), p + Vector2(34, 13)]), col); c.draw_circle(p + Vector2(10, -5), 3, Color(.1, .05, .03, .9))
	for i in 9: var a := PI + (i % 3 - 1) * .42; c.draw_circle(p + Vector2(-12, 3) + Vector2.from_angle(a) * (9 + (i / 3) * 9), 3.4 - (i / 3) * .7, col)

## A head, going hard into something.
func _butt_icon(c: Control, b: Array) -> void:
	var p: Vector2 = b[0]; var R: float = b[1]; var col := Color(INK, .95)
	c.draw_circle(p, R, Color(HOT, .36)); c.draw_arc(p, R, 0, TAU, 64, Color(INK, .8), 2.5, true)
	c.draw_line(p + Vector2(-34, 6), p + Vector2(-10, 0), col, 12, true); c.draw_circle(p + Vector2(-2, -2), 11, col)
	for a in [-.9, 0.0, .9]: var v := Vector2.from_angle(a); c.draw_line(p + Vector2(8, -2) + v * 8, p + Vector2(8, -2) + v * 22, col, 5, true)

## An arrow turning back on itself: look behind you.
func _back_icon(c: Control, b: Array, on: bool) -> void:
	var p: Vector2 = b[0]; var R: float = b[1]; var col := Color(INK, .95 if on else .75)
	c.draw_circle(p, R, Color(1, .97, .9, .22) if on else Color(0, 0, 0, .16)); c.draw_arc(p, R, 0, TAU, 64, Color(INK, .22), 1.5, true)
	c.draw_line(p + Vector2(11, 16), p + Vector2(11, -4), col, 5, true); c.draw_arc(p + Vector2(0, -4), 11, -PI, 0, 24, col, 5, true); c.draw_line(p + Vector2(-11, -4), p + Vector2(-11, 7), col, 5, true)
	c.draw_colored_polygon(PackedVector2Array([p + Vector2(-11, 19), p + Vector2(-21, 5), p + Vector2(-1, 5)]), col)

const READY := .55         # seconds from the end of a run until you can go again
func _end(c: Control, s: Vector2, r: Rect2) -> void:
	var me: MatchSim.Runner = main.me; var won: bool = main.g == main.G.WON; var k := clampf(main.since * 5.0, 0, 1)
	var x := r.position.x + 30; var al := 0; var y := r.position.y + 92
	txt(c, big, main.sim.goal.title(main.sim, me) if won or not main.sim.mortal else ({MatchSim.K.LAVA: "MOLTEN", MatchSim.K.FALL: "BROKEN", MatchSim.K.ARROW: "SHOT", MatchSim.K.BOULDER: "FLATTENED", MatchSim.K.DROWN: "DROWNED", MatchSim.K.SHELL: "BLOWN UP", MatchSim.K.HAIL: "HAILED ON", MatchSim.K.BOLT: "STRUCK", MatchSim.K.EMBER: "BURNED", MatchSim.K.CAT: "TAKEN", MatchSim.K.FOOT: "TRODDEN ON", MatchSim.K.CART: "RUN OVER"}[me.killer] if me.killer >= MatchSim.K.FALL else "TAKEN"), Vector2(x, y), 88, Color(INK if won else Color(1, .45, .32), k), al)
	txt(c, big, "#%d of %d" % [main.sim.goal.place(main.sim, me), main.sim.goal.field(main.sim)], Vector2(x, y + 56), 48, Color(1, .82, .48, k), al)
	# How well, against the best yet
	var goal: Goal = main.sim.goal; var w := minf(s.x * .72, 420.0); var x0 := x; var by := y + 82.0; var f: float = goal.share(main.sim, main.far)
	if f >= 0:
		var b: float = goal.share(main.sim, maxf(main.was_best, main.far)); var grow := f * smoothstep(0.0, .5, main.since)
		c.draw_rect(Rect2(x0, by, w, 10), Color(0, 0, 0, .45 * k)); c.draw_rect(Rect2(x0, by, w * grow, 10), Color(HOT, k)); c.draw_rect(Rect2(x0 + w * b - 2, by - 8, 4, 26), Color(INK, k))
	var top: bool = main.far > main.was_best
	txt(c, med, goal.say(main.far), Vector2(x0, by + 42), 30, Color(INK, k), 0)
	txt(c, med, "new best" if top else "best " + goal.say(main.was_best), Vector2(x0 + w, by + 42), 30, Color(Color(1, .82, .48) if top else INK, k), 2)
	if main.sim.birds.size() > 1: _boards(c, s, r, k)
	var T: Array = main.sim.tables(); for n in T.size(): _board(c, Rect2(r.end.x - 316.0 * (T.size() - n) - 28.0, r.position.y + 30.0, 292, 0), T[n][0], T[n][1], k)
	if main.since > READY: _sides(c); _button(c, _go(), cta()); if main.film.offer(): _share(c)
