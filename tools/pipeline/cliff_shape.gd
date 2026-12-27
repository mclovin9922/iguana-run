extends SceneTree
## Measures the faces of the scanned cliffs, so that the match knows where a body
## touches them without loading a mesh. Writes sim/cliff_shape.gd.
## godot --headless --path . -s tools/pipeline/cliff_shape.gd
const BINS := 40
func _initialize() -> void:
	var out := "class_name CliffShape\n## Made by tools/pipeline/cliff_shape.gd. Per scanned cliff: its box, and how far back the\n## face stands from its foremost point at body height, in %d steps along its length.\n" % BINS
	var boxes := []; var faces := []
	for f in ["coastal_cliff_02", "namaqualand_cliff_02"]:
		var m := World.first_mesh("res://assets/rocks/%s.glb" % f).mesh; var bb := m.get_aabb(); var a := m.surface_get_arrays(0); var V: PackedVector3Array = a[0]; var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var back := []; back.resize(BINS); back.fill(1e9)
		for t in range(0, I.size(), 3):
			for w in [Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(.34, .33, .33), Vector3(.5, .5, 0), Vector3(0, .5, .5)]:
				var v: Vector3 = V[I[t]] * w.x + V[I[t + 1]] * w.y + V[I[t + 2]] * w.z; var h := v.y - bb.position.y
				if h < .35 or h > 1.35: continue
				var b := clampi(int((v.x - bb.position.x) / bb.size.x * BINS), 0, BINS - 1); back[b] = minf(back[b], bb.end.z - v.z)
		for b in BINS: if back[b] > 1e8: back[b] = back[maxi(b - 1, 0)] if back[maxi(b - 1, 0)] < 1e8 else bb.size.z
		boxes.append(bb); faces.append(back.map(func(q): return snappedf(q, .01)))
		print(f, " ", bb, " back ", faces[-1])
	out += "const BOX := %s\nconst FACE := %s\n" % ["[" + ", ".join(boxes.map(func(b): return "[Vector3(%.3f, %.3f, %.3f), Vector3(%.3f, %.3f, %.3f)]" % [b.position.x, b.position.y, b.position.z, b.size.x, b.size.y, b.size.z])) + "]", str(faces)]
	FileAccess.open("res://sim/cliff_shape.gd", FileAccess.WRITE).store_string(out); quit()
