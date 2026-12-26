class_name Scatter extends Node3D
## Many copies of one rock, drawn in at most four batches. Each copy gets the
## detail its size on screen needs, and copies behind the camera are left out.
## Shares are of the scan's triangles; steps are distances in rock sizes.
const SHARE := [1.0, .30, .09, .03]
const STEP := [2.6, 11.0, 34.0]
var at: Array[Transform3D] = []
var mid: PackedVector3Array = []
var rad: PackedFloat32Array = []
var mms: Array[MultiMesh] = []
var nodes: Array[MultiMeshInstance3D] = []
var reach := 0.0             # not drawn beyond this, 0 for no limit
var keep := 0.0              # drawn even behind the camera this near, for its shadow
var _last := PackedInt32Array()

static func make(mesh: Mesh, mat: Material, list: Array[Transform3D], far := 0.0, cap := 1 << 30, shadow := true) -> Scatter:
	var s := Scatter.new(); s.at = list; s.reach = far
	var bb := mesh.get_aabb(); var thin := minf(bb.size.x, minf(bb.size.y, bb.size.z)); var flat := bb.size.length() * .5
	for x in list:
		s.mid.append(x * bb.get_center()); s.rad.append((x.basis * bb.size).length() * .5 if thin / flat > .15 else flat * x.basis.get_scale().x)
	for m in levels(mesh, cap):
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = m; mm.instance_count = list.size(); mm.visible_instance_count = 0; s.mms.append(mm)
		var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = mat; o.custom_aabb = AABB(Vector3(-900, -100, -900), Vector3(1800, 300, 1800))
		if not shadow: o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.add_child(o); s.nodes.append(o); o.visible = false
	return s

static var _made := {}
## The same mesh at falling triangle counts, sharing its shape and its texture layout.
static func levels(mesh: Mesh, cap: int) -> Array:
	var key := "%d %d" % [mesh.get_instance_id(), cap]
	if _made.has(key): return _made[key][1]
	var a := mesh.surface_get_arrays(0); var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a); im.generate_lods(60, 60, [])
	var sets: Array[PackedInt32Array] = [a[Mesh.ARRAY_INDEX]]
	for l in im.get_surface_lod_count(0): sets.append(im.get_surface_lod_indices(0, l))
	var full := sets[0].size(); var out := []
	for share in SHARE:
		var want := minf(full * share, cap * 3 * share / SHARE[0]); var best := sets[0]
		for I in sets: if absf(log(I.size() / want)) < absf(log(best.size() / want)): best = I
		out.append(_only(a, best))
	_made[key] = [mesh, out]; return out

## Keeps just the vertices these triangles use.
static func _only(a: Array, I: PackedInt32Array) -> Mesh:
	var re := PackedInt32Array(); re.resize(a[0].size()); re.fill(-1); var J := PackedInt32Array(); J.resize(I.size())
	var V := PackedVector3Array(); var N := PackedVector3Array(); var U := PackedVector2Array()
	for k in I.size():
		var i := I[k]
		if re[i] < 0: re[i] = V.size(); V.append(a[0][i]); N.append(a[1][i]); U.append(a[Mesh.ARRAY_TEX_UV][i])
		J[k] = re[i]
	var b := []; b.resize(Mesh.ARRAY_MAX); b[0] = V; b[1] = N; b[Mesh.ARRAY_TEX_UV] = U; b[Mesh.ARRAY_INDEX] = J
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b); return m

## f: where the camera looks. The cone is wide, so a quick turn never shows a gap.
func update(c: Vector3, f: Vector3, seen_cos: float) -> void:
	var now := PackedInt32Array(); now.resize(at.size())
	for i in at.size():
		var to := mid[i] - c; var d := to.length(); var r := rad[i]; var gap := d - r; var l := 3
		if reach > 0 and gap > reach or gap > keep and d > r * 1.2 and to.dot(f) + r * 1.3 < d * seen_cos: now[i] = -1; continue
		for k in 3: if gap < STEP[k] * r: l = k; break
		now[i] = l
	if now == _last: return
	_last = now
	for l in 4:
		var n := 0
		for i in now.size(): if now[i] == l: mms[l].set_instance_transform(n, at[i]); n += 1
		mms[l].visible_instance_count = n; nodes[l].visible = n > 0      # an empty batch would still draw one copy
