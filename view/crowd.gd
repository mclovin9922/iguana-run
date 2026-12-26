class_name Crowd extends Node3D
## One species, drawn as two instanced batches (full detail near, light far).
var near := MultiMesh.new()
var far := MultiMesh.new()
var mat := ShaderMaterial.new()
var a := 0
var b := 0
var lod_d := 13.0

func setup(species: String, cap: int, p: Dictionary, has_normal := true) -> Crowd:
	var d := "res://assets/creatures/" + species
	mat.shader = load("res://shaders/creature.gdshader")
	mat.set_shader_parameter("vat_pos", load(d + "_pos.res")); mat.set_shader_parameter("vat_nrm", load(d + "_nrm.res"))
	mat.set_shader_parameter("albedo_tex", load(d + "_albedo.jpg"))
	if has_normal: mat.set_shader_parameter("normal_tex", load(d + "_normal.jpg"))
	for k in p: mat.set_shader_parameter(k, p[k])
	for q in [[near, "_mesh.res"], [far, "_lod.res"]]:
		var mm: MultiMesh = q[0]
		mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = load(d + q[1]); mm.instance_count = cap
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat
		mi.custom_aabb = AABB(Vector3(-900, -100, -900), Vector3(1800, 300, 1800)); add_child(mi)
	return self

func begin() -> void: a = 0; b = 0

func put(x: Transform3D, c: Color, dist: float) -> void:
	if dist < lod_d:
		if a < near.instance_count: near.set_instance_transform(a, x); near.set_instance_custom_data(a, c); a += 1
	elif b < far.instance_count: far.set_instance_transform(b, x); far.set_instance_custom_data(b, c); b += 1

func end() -> void:
	near.visible_instance_count = a; far.visible_instance_count = b
