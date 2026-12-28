class_name Gale extends Node3D
## What the weather looks and sounds like. The rules are in sim/weather.gd: this only
## reads them, so a replay or a server is free to leave it out.

# fog: [colour, thickness, how much of the sky it hides]. sun, amb, sky: shares of the map's own.
# fall: [how many, speed downwards, share of the wind, width, length, colour, flutter]
const LOOKS := {
	STORM = {fog = [Color(.36, .39, .41), .017, .80], sun = .22, amb = .72, sky = .36, wet = 1.0, rain = .85, flash = 11.0,
		falls = [[950, 19.0, 1.5, .016, .85, Color(.84, .89, .94, .50), 0.0], [230, 15.0, 1.3, .05, .07, Color(1.0, 1.0, 1.0, .9), 0.0]]},
	THUNDER = {fog = [Color(.27, .32, .42), .013, .72], sun = .38, amb = .80, sky = .42, wet = 1.0, rain = .75, flash = 7.0, falls = [[900, 18.0, .8, .014, .80, Color(.78, .85, .96, .48), 0.0]]},
	DUST = {fog = [Color(.70, .52, .33), .030, .94], sun = .75, amb = .95, sky = .85, wet = 0.0, falls = [[420, .6, 1.5, .012, .42, Color(.86, .70, .48, .42), .25]]},
	FOG = {fog = [Color(.66, .69, .71), .046, .96], sun = .35, amb = 1.0, sky = .9, wet = .45, falls = []},
	HEAT = {fog = [Color(.88, .74, .53), .0048, .30], sun = 1.35, amb = 1.05, sky = 1.18, wet = 0.0, falls = [[70, -.25, .4, .014, .014, Color(1.0, .92, .72, .5), .5]]},
	EMBERS = {fog = [Color(.46, .24, .17), .010, .45], sun = .75, amb = .85, sky = .62, wet = 0.0, falls = [[300, .9, .6, .055, .07, Color(1.0, .52, .16, 1.0), .6]]},
	ERUPTION = {fog = [Color(.34, .13, .10), .016, .62], sun = .50, amb = .80, sky = .42, wet = 0.0, falls = [[380, 1.2, .9, .055, .07, Color(1.0, .50, .14, 1.0), .7]]}}

var main: Node3D
var kind := "CLEAR"
var L := {}
var mats: Array[ShaderMaterial] = []
var speeds: Array = []
var shift: Array[Vector3] = []
var damp := 0.0
var glare := 0.0                     # lightning, dying away
var _next := 4.0
var _late: Array = []                # thunder on its way: [seconds, how loud]
var lumps: MultiMesh
var lump_mat: StandardMaterial3D
var bolts: Array[MeshInstance3D] = []

func _ready() -> void:
	lumps = MultiMesh.new(); lumps.transform_format = MultiMesh.TRANSFORM_3D; lumps.mesh = World.small_stone(); lumps.instance_count = 18; lumps.visible_instance_count = 0
	lump_mat = StandardMaterial3D.new(); lump_mat.roughness = .25; var o := MultiMeshInstance3D.new(); o.multimesh = lumps; o.material_override = lump_mat; o.custom_aabb = AABB(Vector3(-900, -99, -900), Vector3(1800, 300, 1800)); o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(o)

func dress(kind_: String) -> void:
	if kind_ == kind and L: return
	kind = kind_; L = LOOKS.get(kind, {}); glare = 0.0; _late.clear(); damp = L.get("wet", 0.0) * .8
	for c in get_children(): if c.has_meta("fall"): remove_child(c); c.queue_free()
	mats.clear(); speeds.clear(); shift.clear()
	for f in L.get("falls", []):
		var q := QuadMesh.new(); q.size = Vector2(1, 1); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = q; mm.instance_count = f[0]; var R := RandomNumberGenerator.new(); R.seed = f[0]
		for i in f[0]: mm.set_instance_transform(i, Transform3D(Basis(), Vector3(R.randf(), R.randf(), R.randf())))
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/sky_fall.gdshader"); m.set_shader_parameter("size", Vector2(f[3], f[4])); m.set_shader_parameter("colour", f[5]); m.set_shader_parameter("flutter", f[6]); m.render_priority = 3
		var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = m; o.custom_aabb = AABB(Vector3(-900, -99, -900), Vector3(1800, 300, 1800)); o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.set_meta("fall", true); add_child(o)
		mats.append(m); speeds.append(f); shift.append(Vector3.ZERO)
	RenderingServer.global_shader_parameter_set("rained", damp)

## After the map has set its light for this frame.
func shade(w: World, dt: float) -> void:
	damp = move_toward(damp, L.get("wet", 0.0), dt * .05); RenderingServer.global_shader_parameter_set("rained", damp); glare = maxf(0.0, glare - dt * 3.4)
	var e := w.env; e.background_energy_multiplier = w.look.sky_e
	if L.is_empty(): return
	var F: Array = L.fog; var dry := 1.0 - w.under_k; var lum: float = clampf(w.look.fog.get_luminance() / .52, .30, 1.15); var g := glare * glare
	e.fog_light_color = e.fog_light_color.lerp(F[0] * lum, .9 * dry); e.fog_density = maxf(e.fog_density, F[1]); e.fog_sky_affect = maxf(e.fog_sky_affect, F[2] * dry)
	w.sun.light_energy *= L.sun; e.ambient_light_energy *= L.amb; e.background_energy_multiplier *= L.sky
	if g > 0: e.ambient_light_energy += g * 2.4; e.ambient_light_color = e.ambient_light_color.lerp(Color(.80, .88, 1.0), g); e.fog_light_color = e.fog_light_color.lerp(Color(.85, .92, 1.0), g * .55)

func draw(sim: MatchSim, dt: float, mk: int) -> int:
	var W := sim.weather; var fx: Fx = main.fx; var c: Vector3 = main.cam_pos; var dry: bool = main.world.under_k < .5
	for i in mats.size():
		var f: Array = speeds[i]; var v := W.gust * float(f[2]) * .55 + Vector3(.4, -float(f[1]), .3); if kind == "DUST": v += W.gust.normalized() * 5.0
		shift[i] += v * dt; mats[i].set_shader_parameter("shift", shift[i]); mats[i].set_shader_parameter("way", v.normalized())
	for o in get_children(): if o.has_meta("fall"): o.visible = dry
	if L and dry: _near(W, fx, c, dt)
	# What is on its way down: a shadow that tightens, and the thing itself
	var n := 0
	if W.rule.has("falls"):
		var F: Dictionary = W.rule.falls
		for s in W.strikes:
			if s.t < 0 or s.at.distance_to(c) > 70.0: continue
			var u := clampf(s.t / float(F.warns), 0, 1); var A: Vector3 = s.at + Vector3(0, .26, 0)
			if mk < 94:
				var N: Vector3 = main.course.normal(A.x, A.z) if absf(main.course.height(A.x, A.z) - s.at.y) < .3 else Vector3.UP
				main.marks.set_instance_transform(mk, Transform3D(main.along(0, N, lerpf(3.6, 1.5, u) if F.kind != "BOLT" else 2.6), A)); main.marks.set_instance_color(mk, Color(0, 0, 0, .15 + .85 * u)); mk += 1
			if F.kind == "BOLT":            # the ground tingles: sparks climb out of it
				if randf() < dt * (14.0 + 60.0 * u): fx.puff(A + fx.rnd(1.1) * Vector3(1, .1, 1), Vector3(0, 1.5 + 5.0 * u, 0), Color(.75, 1.15, 2.2), randf_range(.04, .10), randf_range(.2, .5), -4.0, 0.0, 1)
				continue
			var P: Vector3 = s.at + (Vector3(-2.0, 30.0, -5.0) - W.gust * .3) * (1.0 - u)
			if n < 18: var k := .62 if F.kind == "HAIL" else .48; lumps.set_instance_transform(n, Transform3D(Basis(Vector3(.6, .64, .48), main.gt * 7.0 + n).scaled(Vector3.ONE * k), P)); n += 1
			if randf() < dt * 40.0:
				if F.kind == "HAIL": fx.puff(P, Vector3(0, -6, 0), Color(.85, .92, .98), .16, .3, 0, .8, 0)
				else: fx.puff(P, fx.rnd(.6), Color(1.6, .55, .12), .34, .35, -1.0, .4, 0); fx.puff(P, fx.rnd(.5), Color(.16, .13, .12), .4, .9, -.6, 1.8, 0)
	lumps.visible_instance_count = n
	for b in bolts: b.visible = glare > .25 and b.get_meta("t", 0.0) > .25; b.set_meta("t", maxf(0.0, b.get_meta("t", 0.0) - dt * 3.4))
	if L.has("flash") and not main.replay.on and main.g != main.G.MENU:      # somewhere far off
		_next -= dt; if _next <= 0: _next = L.flash * randf_range(.5, 1.6); glare = maxf(glare, randf_range(.35, .6)); _late.append([randf_range(.8, 2.4), -4.0])
	for t in _late: t[0] -= dt; if t[0] <= 0 and main.snd: main.snd.at("boom", c + Vector3(randf_range(-9, 9), 8, -9), t[1], .42)
	_late = _late.filter(func(t): return t[0] > 0)
	return mk

## Little things close to the camera: drops and hailstones bouncing, sand on the move, drifting mist.
func _near(W: Weather, fx: Fx, c: Vector3, dt: float) -> void:
	var fr: Vector3 = -main.cam.global_basis.z; fr.y = 0; fr = fr.normalized(); var spot := func(far: float) -> Vector3: var q: Vector3 = c + fr.rotated(Vector3.UP, randf_range(-.8, .8)) * randf_range(1.5, far); var g: float = main.course.height(q.x, q.z); q.y = maxf(g, main.course.sea(q.x, q.z, fx.t)) if main.course.has_sea(q.x, -q.z) else g; return q
	var many := func(rate: float) -> int: var x := rate * dt; return int(x) + int(randf() < fposmod(x, 1.0))
	if L.has("rain"): for i in many.call(70.0): fx.puff(spot.call(11.0) + Vector3(0, .04, 0), Vector3(randf_range(-.5, .5), 1.1, randf_range(-.5, .5)), Color(.80, .86, .92), randf_range(.03, .07), .22, 7.0, 1.4, 1)
	match kind:
		"STORM":
			for i in many.call(26.0): fx.puff(spot.call(10.0) + Vector3(0, .05, 0), Vector3(randf_range(-1.4, 1.4), randf_range(1.8, 3.4), randf_range(-1.4, 1.4)) + W.gust * .12, Color(1.15, 1.2, 1.25), randf_range(.04, .08), .55, 11.0, 0.0, 1)
			for i in many.call(7.0 * W.blow): fx.puff(spot.call(16.0) + Vector3(0, .8, 0), W.gust * .8 + Vector3(0, .2, 0), Color(.62, .66, .70), randf_range(1.4, 2.8), 2.6, 0.0, 1.2, 0)
		"DUST": for i in many.call(10.0 + 16.0 * W.blow): fx.puff(spot.call(18.0) + Vector3(0, randf() * 1.6, 0), W.gust * .9 + Vector3(1.5, .3, .5), Color(.80, .62, .40) * randf_range(.85, 1.1), randf_range(1.4, 3.6), randf_range(2.6, 3.6), 0.0, 1.1, 0)
		"FOG": for i in many.call(5.0): fx.puff(spot.call(20.0) + Vector3(0, .5, 0), Vector3(.7, .05, .3), L.fog[0] * clampf(main.world.look.fog.get_luminance() / .52, .3, 1.15), randf_range(2.5, 5.0), randf_range(4.0, 6.5), 0.0, .6, 0)

## Lightning, all the way down.
func bolt(p: Vector3) -> void:
	glare = 1.0; var o: MeshInstance3D
	for b in bolts: if b.get_meta("t", 0.0) <= 0: o = b
	if o == null:
		o = MeshInstance3D.new(); var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(.86, .93, 1.0); m.disable_fog = true; m.cull_mode = BaseMaterial3D.CULL_DISABLED; o.material_override = m; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(o); bolts.append(o)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var to := Vector3(randf_range(-9, 9), 58.0, randf_range(-14, 2)); _jag(st, p, p + to, .16, 15)
	for k in 3: var u := randf_range(.25, .8); var a := p + to * u; _jag(st, a, a + Vector3(randf_range(-9, 9), randf_range(-14, -4), randf_range(-6, 6)), .06, 6)
	o.mesh = st.commit(); o.set_meta("t", 1.0); o.visible = true
func _jag(st: SurfaceTool, a: Vector3, b: Vector3, w: float, n: int) -> void:
	var was := a; var s: Vector3 = main.cam.global_basis.x
	for i in range(1, n + 1):
		var q := a.lerp(b, i / float(n)) + (Vector3(randf_range(-1, 1), randf_range(-.5, .5), randf_range(-1, 1)) * a.distance_to(b) * .035 if i < n else Vector3.ZERO); var k := w * (1.0 + 2.0 * i / n)
		for v in [was - s * k, q - s * k, was + s * k, was + s * k, q - s * k, q + s * k]: st.add_vertex(v)
		was = q

## How loud: [rain, extra wind].
func beds(W: Weather) -> Array: return [L.get("rain", 0.0), W.blow * (.75 if kind in ["STORM", "DUST"] else .3) + (.18 if kind in ["STORM", "DUST"] else 0.0)]
