# Packs sculpt.py's output: godot --headless --path . -s tools/pipeline/hero.gd -- <dir>
extends SceneTree
func _initialize():
	var d: String = OS.get_cmdline_user_args()[0]; var f := func(n): return FileAccess.get_file_as_bytes(d + "/" + n)
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[0] = f.call("hv").to_vector3_array(); a[1] = f.call("hn").to_vector3_array(); a[Mesh.ARRAY_TEX_UV] = f.call("huv").to_vector2_array(); a[Mesh.ARRAY_COLOR] = f.call("hc").to_color_array()
	a[Mesh.ARRAY_CUSTOM0] = f.call("hc0").to_float32_array(); a[Mesh.ARRAY_CUSTOM1] = f.call("hc1").to_float32_array(); a[Mesh.ARRAY_INDEX] = f.call("hi").to_int32_array()
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	ResourceSaver.save(m, "res://assets/creatures/lizard_hero.res", ResourceSaver.FLAG_COMPRESS); print("hero ", m.surface_get_array_len(0)); quit()
