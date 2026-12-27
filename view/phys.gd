class_name Phys extends Node3D
## Real motion for things nobody controls: limp bodies made of three weights
## on two joints, and clods and stones that fly, bounce, roll and settle.
## Only the look of the match depends on this, never its result.

class Rag:
	var p := PackedVector3Array()     # head, hips, tail
	var q := PackedVector3Array()     # where they were a step ago
	var up := Vector3.UP
	var spin := 0.0
	var size := 1.0
	var vary := 0.0
	var born := 0.0
	var still := 0.0

const STEP := 1.0 / 60.0
const G := 15.0
const FRONT := .40
const BACK := .46
const CAP := 130
var rags := {}                        # key -> Rag
var h: Callable
var acc := 0.0
var stones: MultiMesh
var stones_node: Node3D
var tone := PackedColorArray()
var pos := PackedVector3Array(); var vel := PackedVector3Array(); var ax := PackedVector3Array()
var ang := PackedFloat32Array(); var om := PackedFloat32Array(); var life := PackedFloat32Array(); var sz := PackedFloat32Array()
var at := 0
var hold := false                     # a tape is moving the bodies
var knocks: Array = []                # [position, speed] of hard landings since last asked

func setup(ground: Callable, mesh: Mesh, mat: Material) -> void:
	h = ground
	pos.resize(CAP); vel.resize(CAP); ax.resize(CAP); ang.resize(CAP); om.resize(CAP); life.resize(CAP); sz.resize(CAP)
	stones = MultiMesh.new(); stones.transform_format = MultiMesh.TRANSFORM_3D; stones.use_colors = true; stones.mesh = mesh; stones.instance_count = CAP
	for i in CAP: stones.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * .0001), Vector3(0, -90, 0)))
	var o := MultiMeshInstance3D.new(); o.multimesh = stones; o.material_override = mat; o.custom_aabb = AABB(Vector3(-900, -99, -900), Vector3(1800, 300, 1800)); add_child(o); stones_node = o; tone.resize(CAP)

func clear() -> void: rags.clear(); laid.clear(); gone.clear(); life.fill(0)

## Bodies that have come to rest: kept for the run, oldest go first.
var laid: Array = []         # [transform, fold a, fold b, vary, injuries]
var gone := {}               # whose limp body is already among them
func lay(key: Variant, r: Rag, flags: float) -> void:
	var q := pose(r); laid.append([q[0], q[1], q[2], r.vary, flags]); gone[key] = true; rags.erase(key)
	if laid.size() > Tune.BODIES_KEPT: laid.pop_front()

## Rock and packed sand blown out of a hole.
func debris(p: Vector3, n: int, power: float, col: Color) -> void:
	for k in n:
		var a := randf() * TAU; var out := randf_range(.15, 1.0); var i := at; at = (at + 1) % CAP
		pos[i] = p + Vector3(cos(a) * .4, .3, sin(a) * .4); vel[i] = Vector3(cos(a) * out * 5.5, randf_range(4.0, 11.0), sin(a) * out * 5.5) * power
		ax[i] = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized(); ang[i] = randf() * TAU; om[i] = randf_range(-14, 14)
		sz[i] = .05 + .26 * pow(randf(), 3.0); life[i] = randf_range(5, 9); var g := randf_range(.55, 1.1); tone[i] = Color(col.r * g, col.g * g, col.b * g)

func rag(key: Variant, at_: Vector3, yaw: float, v: Vector3, size: float, vary: float, now: float) -> Rag:
	if rags.has(key): return rags[key]
	var r := Rag.new(); var f := Vector3(-sin(yaw), 0, -cos(yaw)); r.size = size; r.vary = vary; r.born = now; r.spin = randf_range(-9, 9) * clampf(v.length() / 8.0, .1, 1)
	var c := at_ + Vector3(0, .12, 0); r.p = PackedVector3Array([c + f * FRONT * size, c, c - f * BACK * size]); r.q = r.p.duplicate()
	var kick := Vector3(randf_range(-1, 1), randf_range(-.3, 1), randf_range(-1, 1)) * v.length() * .35
	for i in 3: r.q[i] = r.p[i] - (v + kick * [1.0, 0.0, -1.0][i]) * STEP
	rags[key] = r
	if rags.size() > 60:
		for k in rags.keys(): if now - rags[k].born > 10.0 or now < rags[k].born: rags.erase(k)
	return r

## Everything near a blast gets thrown again, dead or not.
func shove(p: Vector3, radius: float, power: float) -> void:
	if hold: return
	for r: Rag in rags.values():
		var d := r.p[1] - p; var l := d.length()
		if l < radius: r.still = 0; for i in 3: r.q[i] -= (d / (l + .2) * 7.0 + Vector3(0, 6, 0)) * power * (1.0 - l / radius) * STEP * randf_range(.6, 1.4)

func step(dt: float) -> void:
	acc = minf(acc + dt, .1); knocks.clear()
	while acc >= STEP:
		acc -= STEP
		if not hold: for r: Rag in rags.values(): if r.still < .7: _rag(r)
		for i in CAP: if life[i] > 0: _stone(i)
	var n := 0
	for i in CAP:
		if life[i] > 0: stones.set_instance_color(n, tone[i]); stones.set_instance_transform(n, Transform3D(Basis(ax[i], ang[i]).scaled(Vector3(1.2, .8, 1.0) * sz[i] * clampf(life[i], .001, 1)), pos[i])); n += 1
	stones.visible_instance_count = n; stones_node.visible = n > 0

func _rag(r: Rag) -> void:
	var fast := 0.0; var touch := false
	for i in 3:
		var v := r.p[i] - r.q[i]; r.q[i] = r.p[i]; r.p[i] += v * .996 + Vector3(0, -G * STEP * STEP, 0)
		var rad: float = [.085, .10, .05][i] * r.size; var g: float = h.call(r.p[i].x, r.p[i].z) + rad
		if r.p[i].y < g:
			var hit := (r.q[i].y - r.p[i].y) / STEP; touch = true
			if hit > 5.0: knocks.append([r.p[i], hit])
			r.p[i].y = g
			var s := r.p[i] - r.q[i]; r.q[i] = r.p[i] - Vector3(s.x * .80, maxf(0.0, hit * STEP * .22), s.z * .80)   # friction, and a little bounce
		fast = maxf(fast, (r.p[i] - r.q[i]).length() / STEP)
	for k in 4:
		for j in [[0, 1, FRONT], [1, 2, BACK]]:
			var d := r.p[j[1]] - r.p[j[0]]; var l := d.length() + .0001; var e: Vector3 = d * (.5 * (l - j[2] * r.size) / l); r.p[j[0]] += e; r.p[j[1]] -= e
		var d := r.p[2] - r.p[0]; var l := d.length() + .0001; var least := (FRONT + BACK) * r.size * .66   # a spine folds only so far
		if l < least: var e := d * (.5 * (least - l) / l); r.p[0] -= e; r.p[2] += e
	var f := (r.p[0] - r.p[2]).normalized(); r.up = (r.up - f * r.up.dot(f)).normalized().rotated(f, r.spin * STEP)
	if touch:                                      # ends up on its back or its side, not balanced on an edge
		r.spin *= .90; var rest := Vector3(0, -1, 0) if r.up.y < 0 else Vector3(.8, .6, 0); r.up = r.up.slerp((rest - f * rest.dot(f)).normalized(), .05).normalized()
	r.still = r.still + STEP if fast < .25 and touch else 0.0

func _stone(i: int) -> void:
	life[i] -= STEP; if life[i] <= 0: return
	if vel[i] == Vector3.ZERO: return
	vel[i].y -= G * STEP; pos[i] += vel[i] * STEP; ang[i] += om[i] * STEP
	var g: float = h.call(pos[i].x, pos[i].z) + sz[i] * .3
	if pos[i].y < g:
		var n := Vector3(h.call(pos[i].x - .3, pos[i].z) - h.call(pos[i].x + .3, pos[i].z), .6, h.call(pos[i].x, pos[i].z - .3) - h.call(pos[i].x, pos[i].z + .3)).normalized()
		pos[i].y = g; var into := vel[i].dot(n)
		if into < 0: vel[i] -= n * into * 1.34; vel[i] *= .72; om[i] = vel[i].length() / maxf(sz[i], .05) * .35 * signf(om[i])
		if vel[i].length() < .5: vel[i] = Vector3.ZERO

## Where to draw a body, and how far it is folded at each joint. Four angles
## travel in two numbers, 32 steps each.
static func pose(r: Rag) -> Array:
	var f := (r.p[0] - r.p[2]).normalized(); var B := Basis(f.cross(r.up), r.up, -f); var I := B.transposed()
	var a := I * (r.p[0] - r.p[1]).normalized(); var b := I * (r.p[1] - r.p[2]).normalized()
	var enc := func(y: float, x: float) -> float: return roundf(clampf(y / 1.6 * 15.5 + 15.5, 0, 31)) + 32.0 * roundf(clampf(x / 1.6 * 15.5 + 15.5, 0, 31))
	return [Transform3D(B.scaled(Vector3.ONE * r.size), r.p[1] - r.up * .085 * r.size), -(1.0 + enc.call(asin(clampf(a.y, -1, 1)), asin(clampf(a.x, -1, 1)))), 1.0 + enc.call(asin(clampf(b.y, -1, 1)), asin(clampf(b.x, -1, 1)))]
