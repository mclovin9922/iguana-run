# Third detail level for the crowd: godot --headless --path . -s tools/pipeline/far.gd
extends SceneTree
func _initialize():
	for q in [["lizard", 380]]:
		var m: Mesh = load("res://assets/creatures/%s_lod.res" % q[0]); var a: Array = m.surface_get_arrays(0)
		var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a); im.generate_lods(180, 180, [])
		var best: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for l in im.get_surface_lod_count(0):
			var li := im.get_surface_lod_indices(0, l)
			if li.size() / 3 >= q[1] * .6: best = li
		# Keep only the vertices that are still used
		var re := {}; var b := []; b.resize(Mesh.ARRAY_MAX); var I := PackedInt32Array(); var V := PackedVector3Array(); var N := PackedVector3Array(); var U := PackedVector2Array(); var W := PackedVector2Array(); var C := PackedColorArray()
		for i in best:
			if not re.has(i): re[i] = V.size(); V.append(a[0][i]); N.append(a[1][i]); U.append(a[Mesh.ARRAY_TEX_UV][i]); W.append(a[Mesh.ARRAY_TEX_UV2][i]); C.append(a[Mesh.ARRAY_COLOR][i])
			I.append(re[i])
		b[Mesh.ARRAY_VERTEX] = V; b[Mesh.ARRAY_NORMAL] = N; b[Mesh.ARRAY_TEX_UV] = U; b[Mesh.ARRAY_TEX_UV2] = W; b[Mesh.ARRAY_COLOR] = C; b[Mesh.ARRAY_INDEX] = I
		var o := ArrayMesh.new(); o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b); ResourceSaver.save(o, "res://assets/creatures/%s_far.res" % q[0], ResourceSaver.FLAG_COMPRESS)
		print(q[0], " ", I.size() / 3, " tris ", V.size(), " verts")
	quit()
