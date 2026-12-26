# Packs iguana.py's arrays for the game: godot --headless --path . -s <this> -- <dir>
extends SceneTree
const W := 2048
const O := "res://assets/creatures/lizard"
func _initialize():
	var d: String = OS.get_cmdline_user_args()[0]; var f := func(n): return FileAccess.get_file_as_bytes(d + "/" + n)
	var uv: PackedVector2Array = f.call("uv").to_vector2_array(); var nv := uv.size(); var P: PackedVector3Array = f.call("pos").to_vector3_array(); var N: PackedVector3Array = f.call("nrm").to_vector3_array(); var I: PackedInt32Array = f.call("idx").to_int32_array(); var ey: PackedFloat32Array = f.call("eye").to_float32_array()
	var fr := P.size() / nv; var rows := ceili(nv / float(W)); var H := rows * fr
	var pd := PackedFloat32Array(); pd.resize(W * H * 4); var nd := PackedByteArray(); nd.resize(W * H * 4)
	for k in fr:
		for i in nv:
			var o := (k * rows * W + i) * 4; var p := P[k * nv + i]; var q := N[k * nv + i] * .5 + Vector3.ONE * .5
			pd[o] = p.x; pd[o + 1] = p.y; pd[o + 2] = p.z; nd[o] = int(q.x * 255); nd[o + 1] = int(q.y * 255); nd[o + 2] = int(q.z * 255); nd[o + 3] = 255
	var im := Image.create_from_data(W, H, false, Image.FORMAT_RGBAF, pd.to_byte_array()); im.convert(Image.FORMAT_RGBAH)
	ResourceSaver.save(ImageTexture.create_from_image(im), O + "_pos.res", ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(ImageTexture.create_from_image(Image.create_from_data(W, H, false, Image.FORMAT_RGBA8, nd)), O + "_nrm.res", ResourceSaver.FLAG_COMPRESS)
	var V := P.slice(25 * nv, 26 * nv); var U2 := PackedVector2Array(); var C := PackedColorArray()
	for i in nv: U2.append(Vector2(i % W, i / W)); C.append(Color(ey[i], 0, 0))
	var a := []; a.resize(Mesh.ARRAY_MAX); a[0] = V; a[1] = N.slice(25 * nv, 26 * nv); a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TEX_UV2] = U2; a[Mesh.ARRAY_COLOR] = C; a[Mesh.ARRAY_INDEX] = I
	_save(a, "_mesh", 0)
	for q in [["_lod", 1500], ["_far", 420]]:
		var im2 := ImporterMesh.new(); im2.add_surface(Mesh.PRIMITIVE_TRIANGLES, a); im2.generate_lods(120, 60, [])
		var best := I
		for l in im2.get_surface_lod_count(0):
			var li := im2.get_surface_lod_indices(0, l)
			if li.size() / 3 >= q[1] * .7: best = li
		var b := a.duplicate(); b[Mesh.ARRAY_INDEX] = best; _save(b, q[0], 1)
	var h := []; h.resize(Mesh.ARRAY_MAX)
	h[0] = f.call("hv").to_vector3_array(); h[1] = f.call("hn").to_vector3_array(); h[Mesh.ARRAY_TEX_UV] = f.call("huv").to_vector2_array(); h[Mesh.ARRAY_COLOR] = f.call("hc").to_color_array()
	h[Mesh.ARRAY_CUSTOM0] = f.call("hc0").to_float32_array(); h[Mesh.ARRAY_CUSTOM1] = f.call("hc1").to_float32_array(); h[Mesh.ARRAY_INDEX] = f.call("hi").to_int32_array()
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, h, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	ResourceSaver.save(m, O + "_hero.res", ResourceSaver.FLAG_COMPRESS)
	for k in ["albedo", "normal", "cavity"]: DirAccess.copy_absolute(d + "/lizard_%s.jpg" % k, ProjectSettings.globalize_path(O + "_%s.jpg" % k))
	print("rows ", rows, " frames ", fr, " hero tris ", h[Mesh.ARRAY_INDEX].size() / 3); quit()

func _save(a: Array, n: String, trim: int) -> void:
	var b := a
	if trim:
		b = a.duplicate(); var re := {}; var I := PackedInt32Array(); var V := PackedVector3Array(); var N := PackedVector3Array(); var U := PackedVector2Array(); var W2 := PackedVector2Array(); var C := PackedColorArray()
		for i in a[Mesh.ARRAY_INDEX]:
			if not re.has(i): re[i] = V.size(); V.append(a[0][i]); N.append(a[1][i]); U.append(a[Mesh.ARRAY_TEX_UV][i]); W2.append(a[Mesh.ARRAY_TEX_UV2][i]); C.append(a[Mesh.ARRAY_COLOR][i])
			I.append(re[i])
		b[0] = V; b[1] = N; b[Mesh.ARRAY_TEX_UV] = U; b[Mesh.ARRAY_TEX_UV2] = W2; b[Mesh.ARRAY_COLOR] = C; b[Mesh.ARRAY_INDEX] = I
	var o := ArrayMesh.new(); o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b); o.custom_aabb = AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2))
	ResourceSaver.save(o, O + n + ".res", ResourceSaver.FLAG_COMPRESS); print(n, " tris ", b[Mesh.ARRAY_INDEX].size() / 3)
