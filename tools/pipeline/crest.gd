extends SceneTree
## Eight groups of three spines, tail to head, riding on the lizard's own animation:
## godot --headless --path . -s tools/pipeline/crest.gd   ->  assets/creatures/crest.res
const FROM := .335       # along the body, tail end
const TO := -.335
func _init() -> void:
	var a := (load("res://assets/creatures/lizard_mesh.res") as ArrayMesh).surface_get_arrays(0)
	var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var U: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var P := PackedVector3Array(); var c0 := PackedFloat32Array(); var c1 := PackedFloat32Array(); var uv := PackedVector2Array(); var uv2 := PackedVector2Array(); var ix := PackedInt32Array()
	var each := (FROM - TO) / 8.0
	for g in 8: for k in 3:
		var z := FROM - each * (g + .22 + k * .19); var best := -1.0; var bx := 0.0; var tri := [0, 0, 0]; var bw := Vector3(1, 0, 0)
		for t in range(0, I.size(), 3): for q in range(-9, 10):      # the tail lies to one side: the ridge is wherever it is highest
			var x := q * .008
			var A := V[I[t]]; var B := V[I[t + 1]]; var C := V[I[t + 2]]
			if minf(A.x, minf(B.x, C.x)) > x or maxf(A.x, maxf(B.x, C.x)) < x or minf(A.z, minf(B.z, C.z)) > z or maxf(A.z, maxf(B.z, C.z)) < z: continue
			var d := (B.x - A.x) * (C.z - A.z) - (C.x - A.x) * (B.z - A.z); if absf(d) < 1e-9: continue
			var u := ((x - A.x) * (C.z - A.z) - (C.x - A.x) * (z - A.z)) / d; var w := ((B.x - A.x) * (z - A.z) - (x - A.x) * (B.z - A.z)) / d
			if u < -.001 or w < -.001 or u + w > 1.001: continue
			var y := A.y + (B.y - A.y) * u + (C.y - A.y) * w
			if y - absf(x) * .25 > best - absf(bx) * .25: best = y; bx = x; tri = [I[t], I[t + 1], I[t + 2]]; bw = Vector3(1 - u - w, u, w)
		if best < 0: push_error("no back at %.3f" % z); continue
		var ids := tri.map(func(i): return U[i].y * 2048.0 + U[i].x); var tall: float = [.72, 1.0, .78][k]
		var ring := [Vector2(-1, 0), Vector2(0, -1), Vector2(1, 0), Vector2(0, 1)]
		for f in 4:
			for v in [[ring[f], 0.0, -1.0], [ring[(f + 1) % 4], 0.0, 1.0], [Vector2.ZERO, tall, 0.0]]:
				ix.append(P.size()); P.append(Vector3(bx, best, z)); c0.append_array([ids[0], ids[1], ids[2], 0.0]); c1.append_array([bw.x, bw.y, v[2], v[1]]); uv.append(v[0]); uv2.append(Vector2(v[1], g))
	var o := []; o.resize(Mesh.ARRAY_MAX); o[Mesh.ARRAY_VERTEX] = P; o[Mesh.ARRAY_CUSTOM0] = c0; o[Mesh.ARRAY_CUSTOM1] = c1; o[Mesh.ARRAY_TEX_UV] = uv; o[Mesh.ARRAY_TEX_UV2] = uv2; o[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	ResourceSaver.save(m, "res://assets/creatures/crest.res", ResourceSaver.FLAG_COMPRESS); print("spines ", P.size() / 12, "  triangles ", ix.size() / 3); quit()
