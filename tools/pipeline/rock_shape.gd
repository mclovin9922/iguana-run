extends SceneTree
## Measures each scanned rock's outline at the height of a lizard's body:
## godot --headless --path . -s tools/pipeline/rock_shape.gd
## Writes sim/rock_shape.gd: per kind, how far the rock reaches in 24 directions, in shares
## of the radius a match gives it.
const N := 24
func _init() -> void:
	var out := []; var t := ""
	for name_ in World.ROCKS:
		var m := World.first_mesh("res://assets/rocks/%s.glb" % name_).mesh; var bb := m.get_aabb(); var V := m.get_faces(); var c := bb.get_center(); var R := PackedFloat32Array(); R.resize(N)
		for i in range(0, V.size(), 3): for e in 3:
			var a := V[i + e]; var b := V[i + (e + 1) % 3]
			for s in 5:
				var q := a.lerp(b, s / 4.0); var y := (q.y - bb.position.y) / bb.size.y
				if y < .10 or y > .42: continue
				var d := Vector2((q.x - c.x) * 2.15 / bb.size.x, (q.z - c.z) * 2.15 / bb.size.z); var k := posmod(roundi(d.angle() / TAU * N), N); R[k] = maxf(R[k], d.length())
		out.append("[" + ", ".join(Array(R).map(func(v): return "%.2f" % maxf(v, .3))) + "]")
	t = "class_name RockShape\n## Made by tools/pipeline/rock_shape.gd. Per scanned rock: how far it reaches at body height in\n## %d directions round it, as shares of its radius.\nconst N := %d\nconst EDGE := [%s]\n" % [N, N, ",\n\t".join(out)]
	FileAccess.open("res://sim/rock_shape.gd", FileAccess.WRITE).store_string(t); print(t); quit()
