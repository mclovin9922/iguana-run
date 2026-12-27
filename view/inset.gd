class_name Inset extends Control
## What a shark or a sea lion sees, for a moment: you, from below and closing.
var main: Node3D
var vp := SubViewport.new()
var eye := Camera3D.new()
var pic := TextureRect.new()
var who: MatchSim.Pred = null
var t := 0.0
var n := 0

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE; visible = false
	vp.size = Vector2i(288, 288); vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; vp.positional_shadow_atlas_size = 0; vp.mesh_lod_threshold = 4.0; vp.msaa_3d = Viewport.MSAA_DISABLED
	add_child(vp); eye.fov = 46; eye.near = .05; eye.far = 60; vp.add_child(eye)
	pic.texture = vp.get_texture(); pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; pic.mouse_filter = MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/inset.gdshader"); pic.material = m; add_child(pic)

func show_from(q: MatchSim.Pred) -> void:
	vp.world_3d = main.get_viewport().find_world_3d(); who = q; t = 0.0; n = 0; visible = true

func stop() -> void: visible = false; who = null

func step(dt: float, me: MatchSim.Runner) -> void:
	if who == null: return
	t += dt
	if t > Tune.INSET_SECONDS or me == null or me.st != MatchSim.S.SWIM: stop(); return
	var s := get_viewport_rect().size; var w := minf(s.x, s.y) * Tune.INSET_SIZE; var r: Rect2 = main.hud.safe()
	pic.size = Vector2(w, w); pic.position = Vector2(r.end.x - w - 14, r.position.y + 54)
	var k := smoothstep(0.0, .12, t) * smoothstep(Tune.INSET_SECONDS, Tune.INSET_SECONDS - .15, t); (pic.material as ShaderMaterial).set_shader_parameter("open", k)
	# From its snout, always below the surface and never through the player
	var to := me.pos - who.pos; var l := maxf(to.length(), .01); var p := who.pos + to / l * clampf(l - 1.5, .0, 1.2)
	p.y = minf(p.y, main.course.sea(p.x, p.z, main.sim.time) - 1.3); p.y = maxf(p.y, main.ground_h.call(p.x, p.z) + .3)
	eye.fov = clampf(rad_to_deg(2.0 * atan(1.25 / maxf(p.distance_to(me.pos), .5))) , 9.0, 70.0)      # locked on: you fill its eye
	eye.look_at_from_position(p, me.pos + Vector3(sin(t * 7.0) * .06, -.10, 0)); eye.rotate_object_local(Vector3.BACK, sin(t * 5.0) * .07)
	n += 1; if n % 2 == 1: vp.render_target_update_mode = SubViewport.UPDATE_ONCE      # half rate: it is small, and it costs
