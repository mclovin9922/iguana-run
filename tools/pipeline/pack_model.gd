# Packs the arrays written by hawk.py, sealion.py, racer.py and scanfish.py for the game.
# godot --headless --path . -s tools/pipeline/pack_model.gd -- <dir holding one folder per species> <species...>
extends SceneTree
const W := 2048
const O := "res://assets/creatures/"
var dir: String
func rd(s: String, n: String) -> PackedByteArray: return FileAccess.get_file_as_bytes("%s/%s/%s" % [dir, s, n])
func has(s: String, n: String) -> bool: return FileAccess.file_exists("%s/%s/%s" % [dir, s, n])
func _initialize():
	var a := OS.get_cmdline_user_args(); dir = a[0]
	for s in a.slice(1): one(s)
	quit()

func one(s: String) -> void:
	var info := s
	if has(s, "pos"):
		var P: PackedVector3Array = rd(s, "pos").to_vector3_array(); var N: PackedVector3Array = rd(s, "nrm").to_vector3_array()
		var ids := {}; var nv := 0
		for t in ["mid", "lid", "gid"]: if has(s, t): for i in rd(s, t).to_float32_array(): nv = maxi(nv, int(i) + 1)
		for i in rd(s, "hc0").to_float32_array().size() / 4: pass
		var fr: int = {"hawk": 37, "seal": 17}[s]; nv = P.size() / fr; var rows := ceili(nv / float(W)); var H := rows * fr
		var pd := PackedFloat32Array(); pd.resize(W * H * 4); var nd := PackedByteArray(); nd.resize(W * H * 4)
		for k in fr: for i in nv:
			var o := (k * rows * W + i) * 4; var p := P[k * nv + i]; var q := N[k * nv + i] * .5 + Vector3.ONE * .5
			pd[o] = p.x; pd[o + 1] = p.y; pd[o + 2] = p.z; nd[o] = int(q.x * 255); nd[o + 1] = int(q.y * 255); nd[o + 2] = int(q.z * 255); nd[o + 3] = 255
		var im := Image.create_from_data(W, H, false, Image.FORMAT_RGBAF, pd.to_byte_array()); im.convert(Image.FORMAT_RGBAH)
		ResourceSaver.save(ImageTexture.create_from_image(im), O + s + "_pos.res", ResourceSaver.FLAG_COMPRESS)
		ResourceSaver.save(ImageTexture.create_from_image(Image.create_from_data(W, H, false, Image.FORMAT_RGBA8, nd)), O + s + "_nrm.res", ResourceSaver.FLAG_COMPRESS)
		for t in [["m", "_mesh"], ["l", "_lod"], ["g", "_far"]]:
			if not has(s, t[0] + "id"): continue
			var id := rd(s, t[0] + "id").to_float32_array(); var uv := rd(s, t[0] + "uv").to_vector2_array(); var re := {}; var A := arr(); var I := PackedInt32Array(); var V := PackedVector3Array(); var M := PackedVector3Array(); var U := PackedVector2Array(); var U2 := PackedVector2Array(); var C := PackedColorArray()
			for i in id.size():
				var k := Vector3(id[i], snappedf(uv[i].x, .0002), snappedf(uv[i].y, .0002))
				if not re.has(k): re[k] = V.size(); var j := int(id[i]); V.append(P[j]); M.append(N[j]); U.append(uv[i]); U2.append(Vector2(j % W, j / W)); C.append(Color(0, 0, 0))
				I.append(re[k])
			A[0] = V; A[1] = M; A[Mesh.ARRAY_TEX_UV] = U; A[Mesh.ARRAY_TEX_UV2] = U2; A[Mesh.ARRAY_COLOR] = C; flip(I); A[Mesh.ARRAY_INDEX] = I; save(A, s + t[1]); info += " %s %d" % [t[1], I.size() / 3]
		info += " rows %d" % rows
	else:
		for t in [["m", "_mesh"], ["l", "_lod"]]: info += " %s %d" % [t[1], plain(s, t[0], t[1])]
	info += " hero %d" % plain(s, "h", "_hero"); print(info)
	for k in ["albedo", "normal"]: if has(s, k + ".jpg"): DirAccess.copy_absolute("%s/%s/%s.jpg" % [dir, s, k], ProjectSettings.globalize_path(O + s + "_%s.jpg" % k))

func arr() -> Array: var a := []; a.resize(Mesh.ARRAY_MAX); return a
## Godot winds triangles the other way round from the sculpting scripts.
func flip(I: PackedInt32Array) -> void: for i in range(0, I.size(), 3): var t := I[i + 1]; I[i + 1] = I[i + 2]; I[i + 2] = t
func plain(s: String, t: String, n: String) -> int:
	var A := arr(); A[0] = rd(s, t + "v").to_vector3_array(); A[1] = rd(s, t + "n").to_vector3_array()
	if has(s, t + "uv"): A[Mesh.ARRAY_TEX_UV] = rd(s, t + "uv").to_vector2_array()
	if has(s, t + "c"): A[Mesh.ARRAY_COLOR] = rd(s, t + "c").to_color_array()
	elif not has(s, "pos") and s != "snake": var C := PackedColorArray(); C.resize(A[0].size()); C.fill(Color(0, 0, 0)); A[Mesh.ARRAY_COLOR] = C
	var f := 0
	if t == "h" and has(s, "hc0"):
		A[Mesh.ARRAY_CUSTOM0] = rd(s, "hc0").to_float32_array(); A[Mesh.ARRAY_CUSTOM1] = rd(s, "hc1").to_float32_array(); f = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
	var I := rd(s, t + "i").to_int32_array(); flip(I); A[Mesh.ARRAY_INDEX] = I; save(A, s + n, f); return I.size() / 3

func save(a: Array, n: String, f := 0) -> void:
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, f); m.custom_aabb = AABB(Vector3(-1.3, -1.3, -1.3), Vector3(2.6, 2.6, 2.6)); ResourceSaver.save(m, O + n + ".res", ResourceSaver.FLAG_COMPRESS)
