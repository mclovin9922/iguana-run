class_name Fx extends MultiMeshInstance3D
## Ring buffer of GPU-animated sprites. Emitting costs one instance write.
const CAP := 3600
var i := 0
var t := 0.0
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	var q := QuadMesh.new(); q.size = Vector2.ONE
	multimesh = MultiMesh.new(); multimesh.transform_format = MultiMesh.TRANSFORM_3D; multimesh.use_custom_data = true
	multimesh.mesh = q; multimesh.instance_count = CAP
	for k in CAP: multimesh.set_instance_custom_data(k, Color(-99, .01, 0, 0))
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/puff.gdshader"); m.set_shader_parameter("atlas", load("res://assets/env/puffs.png"))
	material_override = m; cast_shadow = SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-900, -100, -900), Vector3(1800, 300, 1800))

func puff(pos: Vector3, vel: Vector3, col: Color, size: float, life: float, grav := 0.0, grow := 1.5, sprite := 0) -> void:
	multimesh.set_instance_transform(i, Transform3D(Basis(vel, Vector3(grav, size, grow), Vector3(col.r, col.g, col.b)), pos))
	multimesh.set_instance_custom_data(i, Color(t, life, sprite, rng.randf_range(-3, 3)))
	i = (i + 1) % CAP

func clear() -> void: for k in CAP: multimesh.set_instance_custom_data(k, Color(-99, .01, 0, 0))

func rnd(s: float) -> Vector3: return Vector3(rng.randf_range(-s, s), rng.randf_range(0, s), rng.randf_range(-s, s))

static var SAND := Color(.43, .345, .24)      # each map has its own
const FOAM := Color(.86, .92, .92)

func kick(p: Vector3, back: Vector3) -> void:
	puff(p + Vector3(0, .05, 0), back * 1.2 + rnd(.8) + Vector3(0, .9, 0), SAND * rng.randf_range(.7, 1.1), .13, .42, 3.0, 2.0, 0)
	if rng.randf() < .5: puff(p + Vector3(0, .05, 0), back * 2.2 + rnd(1.0) + Vector3(0, 1.9, 0), SAND * .8, .20, .5, 9.0, .8, 1)

func burst(p: Vector3, n: int, pow_: float, col := SAND) -> void:
	for k in n:
		puff(p, rnd(pow_) + Vector3(0, pow_ * .5, 0), col * rng.randf_range(.65, 1.1), rng.randf_range(.25, .6), rng.randf_range(.5, 1.1), 6.0, 2.0, 0 if k % 3 else 1)

var wet: Callable           # is this spot in the sea?
## Low gore: just more sand. Full: a brief red puff.
func blood(p: Vector3, n: int, pow_: float) -> void:
	burst(p, n * 2 if Save.gore else n, pow_, (Color(.42, .03, .02) if Save.gore else FOAM if wet.is_valid() and wet.call(p) else SAND))

## A star of light off a bow being drawn.
func glint(p: Vector3, k: float) -> void:
	puff(p, Vector3.ZERO, Color(1.0, .97, .86), 2.6 * k, .32, 0.0, .5, 0); puff(p, Vector3.ZERO, Color(1, 1, 1), 1.1 * k, .4, 0.0, .2, 0)

## Ground thrown up by something hitting it like a shell: a fast dark column,
## clods that rain back down, and dust that hangs about afterwards.
func mortar(p: Vector3, k: float, col := SAND) -> void:
	for i in int(26 * k):
		var u := rng.randf(); puff(p, Vector3(rng.randf_range(-1.6, 1.6), 4.0 + u * 13.0, rng.randf_range(-1.6, 1.6)) * k, col * rng.randf_range(.45, .9), rng.randf_range(.5, 1.0) * k, rng.randf_range(.7, 1.4), 9.0, 2.4, 0)
	for i in int(34 * k): puff(p, rnd(9.0 * k) + Vector3(0, 4.5 * k, 0), col * rng.randf_range(.3, .7), rng.randf_range(.10, .34), rng.randf_range(.8, 1.5), 15.0, 0.0, 1)
	for i in int(14 * k):
		var a := i * TAU / int(14 * k); puff(p + Vector3(0, .2, 0), Vector3(cos(a), .12, sin(a)) * 9.0 * k, col * 1.1, .7 * k, rng.randf_range(.9, 1.5), 0.0, 3.0, 0)
	for i in int(6 * k): puff(p + rnd(1.0) + Vector3(0, 1.0, 0), rnd(1.2), col * 1.2, 1.7 * k, 2.4, -.2, 1.6, 0)

## High explosive: a flash and a ball of fire inside the dirt, then black smoke.
func shell(p: Vector3, k: float, col := SAND) -> void:
	for i in 9: puff(p + rnd(.5), rnd(3.0) + Vector3(0, 2.5, 0), Color(1.0, .50 + rng.randf() * .32, .14), rng.randf_range(.8, 1.7) * k, rng.randf_range(.12, .30), -2.0, 1.6, 0)
	for i in 16: puff(p, rnd(11.0) + Vector3(0, 5.0, 0), Color(1.0, .58, .18), rng.randf_range(.05, .11), rng.randf_range(.4, 1.0), 13.0, 0.0, 1)
	mortar(p, k, col)
	for i in 12: puff(p + rnd(.9), Vector3(rng.randf_range(-.6, .9), rng.randf_range(2.0, 5.5), rng.randf_range(-.6, .6)), Color(.30, .27, .235) * rng.randf_range(.75, 1.4), rng.randf_range(1.0, 1.9) * k, rng.randf_range(1.5, 2.4), -1.2, 2.2, 0)

func splash(p: Vector3, n: int, pow_: float) -> void:
	for k in n:
		puff(p, rnd(pow_) + Vector3(0, pow_ * .8, 0), FOAM * rng.randf_range(.8, 1.05), rng.randf_range(.3, .8), rng.randf_range(.4, .95), 9.0, 1.4, 1 if k % 3 else 0)

func feathers(p: Vector3) -> void:
	for k in 7: puff(p, rnd(2.5), Color(.42, .33, .25) * rng.randf_range(.7, 1.4), .13, rng.randf_range(.9, 1.8), 1.2, 0.0, 2)

func bubbles(p: Vector3, n: int) -> void:
	for k in n: puff(p + rnd(.3), rnd(.8), Color(.55, .85, .82), rng.randf_range(.12, .3), rng.randf_range(.6, 1.3), -2.5, .6, 1)

## Fine sand hanging in the air, always blowing across the view.
func haze(c: Vector3, f: Vector3) -> void:
	var p := c + f * rng.randf_range(3.0, 16.0) + Vector3(rng.randf_range(-9, 9), rng.randf_range(-.4, 1.2), rng.randf_range(-3, 3))
	puff(p, Vector3(rng.randf_range(2.0, 4.0), .25, .8), Color(.74, .66, .54), rng.randf_range(1.6, 3.4), rng.randf_range(2.6, 4.2), 0.0, .8, 0)
