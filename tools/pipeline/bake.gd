# Bakes rigged GLBs into static meshes + vertex-animation textures (VAT).
# Output space: nose points to -Z, up +Y, body length 1.
extends SceneTree
const W=2048
const OUT="/home/user/iguana-run/assets/creatures/"
# name: [forward axis in source, clips [[anim, frames]], feet_on_ground, lod_tris]
var CFG={
 "lizard":[Vector3(0,0,1),[["Armature|WALK_002",24],["Armature|idle",10],["Armature|ATAC",14]],true,1700],
 "hawk":[Vector3(1,0,0),[["CINEMA_4D_Principal",16]],false,900],
 "shark":[Vector3(-1,0,0),[["Action",24]],false,1500],
 "eel":[Vector3(0,0,1),[["Swim Cycle",20]],false,1200],
 "snake":[Vector3(0,0,1),[],true,1500],
 "seal":[Vector3(0,0,1),[],false,900]}
func _initialize(): run()
func run():
	for f in CFG: await bake(f,CFG[f])
	quit()
func bake(f,c):
	var d=GLTFDocument.new(); var s=GLTFState.new(); d.append_from_file("res://m/"+f+".glb",s)
	var n=d.generate_scene(s); root.add_child(n)
	var aps=n.find_children("*","AnimationPlayer",true,false)
	var ap=aps[0] if aps else null
	var mis=n.find_children("*","MeshInstance3D",true,false)
	mis.sort_custom(func(a,b):return a.mesh.surface_get_array_len(0)>b.mesh.surface_get_array_len(0))
	var fw=c[0]; var B=Basis(Vector3.UP.cross(-fw),Vector3.UP,-fw).inverse() # source->ours
	var shots=[]; var clips=[]; var start=0
	if c[1].is_empty() or ap==null: shots.append(["",0.0]); clips.append([0,1]); shots.append(["",0.0])
	else:
		for cl in c[1]:
			clips.append([start,cl[1]]); start+=cl[1]+1
			var L=ap.get_animation(cl[0]).length
			for i in cl[1]+1: shots.append([cl[0],L*(i%cl[1])/cl[1]])
	var frames=[]
	for sh in shots:
		if sh[0]!="":
			ap.play(sh[0]); ap.seek(sh[1],true); ap.pause()
		for sk in n.find_children("*","Skeleton3D",true,false): sk.force_update_all_bone_transforms()
		await process_frame
		var P=PackedVector3Array(); var N=PackedVector3Array()
		for mi in mis:
			var sk=mi.get_node_or_null(mi.skeleton); var skd=sk is Skeleton3D and mi.skin
			var m=mi.bake_mesh_from_current_skeleton_pose() if skd else mi.mesh
			var x=sk.global_transform if skd else mi.global_transform
			var a=m.surface_get_arrays(0); var nb=x.basis.inverse().transposed()
			for v in a[Mesh.ARRAY_VERTEX]: P.append(B*(x*v))
			for v in a[Mesh.ARRAY_NORMAL]: N.append((B*(nb*v)).normalized())
		frames.append([P,N])
	# normalise using first frame
	var bb=AABB(frames[0][0][0],Vector3.ZERO)
	for v in frames[0][0]: bb=bb.expand(v)
	var sc=1.0/bb.size.z; var off=-bb.get_center()
	if c[2]: off.y=-bb.position.y
	var nv=frames[0][0].size(); var rows=int(ceil(float(nv)/W)); var H=rows*frames.size()
	var pd=PackedFloat32Array(); pd.resize(W*H*4); var nd=PackedByteArray(); nd.resize(W*H*4)
	for k in frames.size():
		for i in nv:
			var p=(frames[k][0][i]+off)*sc; var o=(k*rows*W+i)*4
			pd[o]=p.x; pd[o+1]=p.y; pd[o+2]=p.z
			var q=frames[k][1][i]*.5+Vector3.ONE*.5
			nd[o]=int(q.x*255); nd[o+1]=int(q.y*255); nd[o+2]=int(q.z*255); nd[o+3]=255
	var im=Image.create_from_data(W,H,false,Image.FORMAT_RGBAF,pd.to_byte_array()); im.convert(Image.FORMAT_RGBAH)
	ResourceSaver.save(ImageTexture.create_from_image(im),OUT+f+"_pos.res",ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(ImageTexture.create_from_image(Image.create_from_data(W,H,false,Image.FORMAT_RGBA8,nd)),OUT+f+"_nrm.res",ResourceSaver.FLAG_COMPRESS)
	# mesh
	var V=PackedVector3Array(); var NN=frames[0][1]; var UV=PackedVector2Array(); var U2=PackedVector2Array(); var C=PackedColorArray(); var I=PackedInt32Array()
	for v in frames[0][0]: V.append((v+off)*sc)
	var base=0; var j=0
	for mi in mis:
		var a=mi.mesh.surface_get_arrays(0)
		for i in a[Mesh.ARRAY_VERTEX].size():
			UV.append(a[Mesh.ARRAY_TEX_UV][i] if a[Mesh.ARRAY_TEX_UV] else Vector2.ZERO); U2.append(Vector2((base+i)%W,(base+i)/W)); C.append(Color(1.0 if j>0 and a[Mesh.ARRAY_VERTEX].size()<200 else 0.0,0,0))
		for t in a[Mesh.ARRAY_INDEX]: I.append(base+t)
		base+=a[Mesh.ARRAY_VERTEX].size(); j+=1
	var arr=[]; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX]=V; arr[Mesh.ARRAY_NORMAL]=NN; arr[Mesh.ARRAY_TEX_UV]=UV; arr[Mesh.ARRAY_TEX_UV2]=U2; arr[Mesh.ARRAY_COLOR]=C; arr[Mesh.ARRAY_INDEX]=I
	save_mesh(arr,OUT+f+"_mesh.res")
	var im2=ImporterMesh.new(); im2.add_surface(Mesh.PRIMITIVE_TRIANGLES,arr); im2.generate_lods(60,25,[])
	var best=I; 
	for l in im2.get_surface_lod_count(0):
		var li=im2.get_surface_lod_indices(0,l); 
		if li.size()/3>=c[3]*.6: best=li
	var a2=arr.duplicate(); a2[Mesh.ARRAY_INDEX]=best; save_mesh(a2,OUT+f+"_lod.res")
	for k in mis.size():
		var mt=mis[k].mesh.surface_get_material(0)
		if mt and mt.albedo_texture and (k==0 or mis[k].mesh.surface_get_array_len(0)>200):
			var t=mt.albedo_texture.get_image(); if t.is_compressed(): t.decompress()
			t.save_jpg(OUT+f+("_albedo.jpg" if k==0 else "_albedo%d.jpg"%k),.9)
			if mt.normal_texture and k==0: 
				var u=mt.normal_texture.get_image(); if u.is_compressed(): u.decompress()
				u.save_jpg(OUT+f+"_normal.jpg",.9)
	print(f," verts ",nv," tris ",I.size()/3," lod ",best.size()/3," rows ",rows," frames ",frames.size()," clips ",clips," size ",bb.size*sc)
	n.queue_free()
func save_mesh(arr,p):
	var m=ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	m.custom_aabb=AABB(Vector3(-1,-1,-1),Vector3(2,2,2)); ResourceSaver.save(m,p,ResourceSaver.FLAG_COMPRESS)
