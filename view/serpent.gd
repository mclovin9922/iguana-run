class_name Serpent extends Node3D
## Snakes and morays. Each one keeps the trail its head has drawn, and the
## body lies along it, so it pours itself over the ground instead of sliding.
const N := 32

class Body:
	var trail := PackedVector3Array()   # newest first, spaced by STEP
	var pts := PackedVector3Array()     # what was drawn last
	var dist := 0.0                     # head travel, drives the slither
	var gape := 0.0
	var rear := 0.0
	var wrap := 0.0
	var lunge := 0.0
	var prey := Transform3D()           # the lizard it has hold of, see Grip
	var out := Vector3.ZERO             # sideways push that keeps it out of rocks
	var seen := false

const STEP := .11
const HEAD := .28          # stiff length behind the snout
var L := 4.0
var clear: Callable       # pushes a point out of rocks
var weave := .17
var mesh_mm: Array[MultiMesh] = [MultiMesh.new(), MultiMesh.new(), MultiMesh.new()]
var mat := ShaderMaterial.new()
var nodes: Array[MultiMeshInstance3D] = []
var img: Image
var tex: ImageTexture
var data := PackedFloat32Array()
var rows := 0
var n := [0, 0, 0]
var used := 0

func setup(species: String, cap: int, length: float, p: Dictionary) -> Serpent:
	L = length; rows = cap; data.resize(N * cap * 4)
	img = Image.create_from_data(N, cap, false, Image.FORMAT_RGBAF, data.to_byte_array()); tex = ImageTexture.create_from_image(img)
	var d := "res://assets/creatures/" + species
	mat.shader = load("res://shaders/serpent.gdshader")
	mat.set_shader_parameter("spine", tex); mat.set_shader_parameter("points", float(N)); mat.set_shader_parameter("len", L); if ResourceLoader.exists(d + "_albedo.jpg"): mat.set_shader_parameter("albedo_tex", load(d + "_albedo.jpg"))
	for k in p: mat.set_shader_parameter(k, p[k])
	for i in 3:
		var mm := mesh_mm[i]
		mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.use_colors = true; mm.mesh = load(d + ["_hero.res", "_mesh.res", "_lod.res"][i]); mm.instance_count = cap
		for j in cap: mm.set_instance_color(j, Color.WHITE)   # see Crowd
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat
		mi.custom_aabb = AABB(Vector3(-900, -100, -900), Vector3(1800, 300, 1800)); add_child(mi); nodes.append(mi)
	return self

func begin() -> void: n = [0, 0, 0]; used = 0

## A resting body: a loose coil, head outermost.
static func coil(b: Body, c: Vector3, yaw: float, length: float, h: Callable) -> void:
	b.trail.clear(); var a := yaw; var r := .62; var i := 0
	while i * STEP < length + 1.0:
		var q := c + Vector3(cos(a) * r, 0, sin(a) * r); q.y = h.call(q.x, q.z) + .05 + i * .0012
		b.trail.append(q); a += STEP / r; r = maxf(.24, r - .0085); i += 1
	b.seen = true

## Extends the trail to where the head is now, adding the slither.
func follow(b: Body, head: Vector3, h: Callable) -> void:
	if b.trail.is_empty() or b.trail[0].distance_to(head) > 5.0:
		b.trail.clear()
		for i in int(L / STEP) + 6: b.trail.append(head + Vector3(0, 0, i * STEP))
	var d := head - b.trail[0]; d.y = 0; var l := d.length()
	var guard := 0
	while l > STEP and guard < 60:
		guard += 1
		b.dist += STEP
		var f := d / l; var q := b.trail[0] + f * STEP
		var w := cos(b.dist * 3.6) * weave * 3.6 * STEP   # sideways step, so the path itself waves
		q += Vector3(-f.z, 0, f.x) * w; q.y = h.call(q.x, q.z) + .06
		b.trail.insert(0, q); d = head - q; d.y = 0; l = d.length() - weave * .9
	var m := int(L / STEP) + 8
	if b.trail.size() > m: b.trail.resize(m)

## Draws one body. face: unit vector the head points along.
func put(b: Body, head: Vector3, face: Vector3, thick: float, vary: float, dist: float, dt: float, h: Callable, free := false) -> void:
	if used >= rows or b.trail.size() < 3: return
	var near := 0 if dist < 5.5 and n[0] < 3 else 1 if dist < 17.0 else 2
	var o := used * N * 4; var snap := b.pts.size() != N
	if snap: b.pts.resize(N)
	var step := L / (N - 1); var tr := b.trail; var m := tr.size()
	# Joined on so that the first point is exactly the head
	var off := head - tr[0]
	var lead := clampf(Vector2(off.x, off.z).length() - weave * .9, 0, STEP)   # how far the head is past the last point
	var S := Vector3(-face.z, 0, face.x)
	var used_up := Grip.length() if b.wrap > .01 else 0.0; var leave := b.prey * Grip.coil(used_up) if b.wrap > .01 else Vector3.ZERO; var leave_v := (leave - b.prey * Grip.coil(used_up - .12)).normalized() if b.wrap > .01 else Vector3.ZERO
	var neck := head        # where the raised neck meets the head, found on the way up
	for i in range(N - 1, -1, -1):
		var s := i * step; var k := maxf(s - lead - minf(s, used_up + .15) * b.wrap, 0) / STEP; var j := mini(int(k), m - 2); var q := tr[j].lerp(tr[j + 1], minf(k - j, 1.0))
		q += off * exp(-s * 2.2)
		if b.rear > .01:
			# Neck gathered into an S with the head held level, looking at its prey
			var u := clampf(1.0 - (s - HEAD) / 1.5, 0, 1); var e := u * u * (3 - 2 * u)
			if s >= HEAD:
				q.y += e * 1.12 * b.rear
				q += (-face * sin(u * PI) * .22 - face * u * .30 + S * sin(u * TAU) * .24) * b.rear
				neck = q
			else: q = q.lerp(neck + face * (HEAD - s) - Vector3(0, (HEAD - s) * .22, 0), minf(b.rear * 2.0, 1.0))
		if dist < 17.0 and clear.is_valid(): q += clear.call(q, .06)
		if b.wrap > .01:
			# Neck along the nape, then coils laid on the ribs; the rest spills off to the ground
			if s < used_up: q = q.lerp(b.prey * Grip.coil(s), b.wrap)
			else:
				var u := s - used_up; var g := leave + leave_v * u - Vector3(0, 2.2 * u * u, 0); if not free: g.y = maxf(g.y, h.call(g.x, g.z) + .05)
				q = q.lerp(g, b.wrap * (1.0 - smoothstep(.10, .75, u)))
		if not free and (b.wrap < .5 or s > used_up): q.y = maxf(q.y, h.call(q.x, q.z) + .05)
		if not snap: q = b.pts[i].lerp(q, maxf(1.0 - exp(-dt * (38.0 - i * .5)), smoothstep(.75, 1.0, b.wrap) if s < used_up else 0.0))
		b.pts[i] = q; o = (used * N + i) * 4
		data[o] = q.x; data[o + 1] = q.y; data[o + 2] = q.z
	mesh_mm[near].set_instance_transform(n[near], Transform3D.IDENTITY); mesh_mm[near].set_instance_custom_data(n[near], Color(used, thick, b.gape, vary)); n[near] += 1; used += 1

func end() -> void:
	for i in 3: mesh_mm[i].visible_instance_count = n[i]; nodes[i].visible = n[i] > 0      # see Crowd.end
	if used: img.set_data(N, rows, false, Image.FORMAT_RGBAF, data.to_byte_array()); tex.update(img)
