class_name Crowd extends Node3D
## One species, drawn as instanced batches by distance: full detail close up,
## light further off, and a few hundred triangles each in the distance.
var tiers: Array[MultiMesh] = []
var nodes: Array[MultiMeshInstance3D] = []
var n: PackedInt32Array = []
var held: Array[PackedFloat32Array] = []      # instance colour alpha now set, see Grip
var reach: PackedFloat32Array = [13.0, 30.0, 1e9]
var mat := ShaderMaterial.new()
var mats: Array[ShaderMaterial] = []
var crest: MultiMesh                          # the score along the back, see tools/pipeline/crest.gd
var crest_node: MultiMeshInstance3D
var lit := -1                                 # groups alight on the next one drawn; -1, it has no crest
var crests := 0

func setup(species: String, cap: int, p: Dictionary, has_normal := true, near_cap := 0, hero_cap := 0, size := 1.0) -> Crowd:
	var d := "res://assets/creatures/" + species
	mat.shader = load("res://shaders/creature.gdshader")
	if ResourceLoader.exists(d + "_pos.res"): mat.set_shader_parameter("vat_pos", load(d + "_pos.res")); mat.set_shader_parameter("vat_nrm", load(d + "_nrm.res"))
	mat.set_shader_parameter("albedo_tex", load(d + "_albedo.jpg"))
	if has_normal: mat.set_shader_parameter("normal_tex", load(d + "_normal.jpg"))
	for k in p: mat.set_shader_parameter(k, p[k])
	if ResourceLoader.exists(d + "_cavity.jpg"):
		mat.set_shader_parameter("cavity_tex", load(d + "_cavity.jpg")); mat.set_shader_parameter("scale_tex", load("res://assets/creatures/scales.png")); mat.set_shader_parameter("sculpt", 1.0)
	mats.append(mat)
	if hero_cap: reach = [4.6 * size, 13.0 * size, 30.0 * size, 1e9]
	for s in ["_hero.res", "_mesh.res", "_lod.res", "_far.res"]:
		var hero: bool = s == "_hero.res"
		if hero and not hero_cap or not ResourceLoader.exists(d + s): continue
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.use_colors = true; mm.mesh = load(d + s)
		mm.instance_count = hero_cap if hero else near_cap if near_cap and s == "_mesh.res" else cap; tiers.append(mm); n.append(0); var no := PackedFloat32Array(); no.resize(mm.instance_count); no.fill(1.0); held.append(no)
		for i in mm.instance_count: mm.set_instance_color(i, Color.WHITE)   # without these the browser renderer reads vertex colours as zero
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat
		if hero: var hm: ShaderMaterial = mat.duplicate(); hm.shader = load("res://shaders/creature_hero.gdshader"); mats.append(hm); mi.material_override = hm
		if s == "_far.res": mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-900, -100, -900), Vector3(1800, 300, 1800)); add_child(mi); nodes.append(mi)
	return self

func begin() -> void: n.fill(0); crests = 0; lit = -1

func wear_crests() -> void:
	crest = MultiMesh.new(); crest.transform_format = MultiMesh.TRANSFORM_3D; crest.use_custom_data = true; crest.mesh = load("res://assets/creatures/crest.res"); crest.instance_count = 32; crest.visible_instance_count = 0
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/crest.gdshader"); for k in ["vat_pos", "vat_nrm", "rows", "wave_k"]: m.set_shader_parameter(k, mat.get_shader_parameter(k))
	crest_node = MultiMeshInstance3D.new(); crest_node.multimesh = crest; crest_node.material_override = m; crest_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; crest_node.custom_aabb = AABB(Vector3(-900, -100, -900), Vector3(1800, 300, 1800)); add_child(crest_node)

func put(x: Transform3D, c: Color, dist: float, grip := 1.0) -> void:
	if lit >= 0 and crest and crests < crest.instance_count: crest.set_instance_transform(crests, x); crest.set_instance_custom_data(crests, Color(c.r, c.g, c.b, lit + clampf((dist - 4.0) / 45.0, 0, .9))); crests += 1
	for t in tiers.size():
		var last := t == tiers.size() - 1
		if (dist > reach[t] and not last) or n[t] >= tiers[t].instance_count: continue
		tiers[t].set_instance_transform(n[t], x); tiers[t].set_instance_custom_data(n[t], c)
		if held[t][n[t]] != grip: held[t][n[t]] = grip; tiers[t].set_instance_color(n[t], Color(1, 1, 1, grip))
		n[t] += 1; return

## An empty batch must be hidden: the engine still draws one copy of its mesh.
func end() -> void:
	for t in tiers.size(): tiers[t].visible_instance_count = n[t]; nodes[t].visible = n[t] > 0
	if crest: crest.visible_instance_count = crests; crest_node.visible = crests > 0
