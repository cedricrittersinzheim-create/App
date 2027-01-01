extends SceneTree
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	var total:=0
	var realistic:=0
	var shared_ids:Dictionary={}
	for culture in ["alpine","highland","river"]:
		g.reset_world(culture,707,64)
		for kind in g.sim.catalogue:
			if not g.sim.catalogue[kind].enabled:continue
			var b:={"type":kind,"rot":2,"id":777}
			var model=g.m8_buildings.instantiate(g,g.world,b,g.sim,Vector3.ZERO,Vector3(1,1,1))
			assert(model!=null and model.get_meta("building_type")==kind and g.m8_buildings.model_bounds(model).is_finite())
			assert(model.find_child("ArchitecturalDetails",true,false)==null,"Procedural overlay on "+culture+"/"+kind)
			model.free()
			# Native model: only the Blender building itself, without procedural overlays.
			model=g.m8_buildings.instantiate(g,g.world,b,g.sim,Vector3.ZERO,Vector3(1,1,1),true)
			assert(model!=null)
			total+=1
			assert(model.find_child("ArchitecturalDetails",true,false)==null,"Procedural overlay on "+culture+"/"+kind)
			assert(model.find_child("Ladung",true,false)==null)
			var entry=g.m8_buildings.contract("building/"+culture+"/"+kind)
			var source=(load("res://"+str(entry.path)) as PackedScene).instantiate()
			var original:Dictionary={}
			for part in source.find_children("*","MeshInstance3D",true,false):
				original[source.get_path_to(part)]=true
			var actual:=0
			var textured:=0
			for part in model.find_children("*","MeshInstance3D",true,false):
				if part.name=="OverviewMesh":continue
				actual+=1
				assert(original.has(model.get_path_to(part)),"Unexpected added mesh "+str(part.name)+" on "+culture+"/"+kind)
				assert(part.material_override==null,"Unexpected material override on "+culture+"/"+kind+"/"+str(part.name))
				for i in part.mesh.get_surface_count():
					var mat=part.mesh.surface_get_material(i)
					assert(mat is StandardMaterial3D and mat.resource_name.begins_with("PR_"),"Non-realistic material on "+culture+"/"+kind)
					if mat.albedo_texture!=null:
						textured+=1
						for t in [mat.albedo_texture,mat.normal_texture,mat.roughness_texture]:
							if t==null:continue
							assert(t.resource_path.begins_with("res://assets_m8/shared/"),"Texture is not shared: "+t.resource_path)
							assert(t.get_width()>0 and t.get_height()>0)
							var id=t.get_instance_id()
							if shared_ids.has(t.resource_path):assert(shared_ids[t.resource_path]==id)
							shared_ids[t.resource_path]=id
			assert(actual==original.size() and textured>0,"Missing realistic building geometry or textures "+culture+"/"+kind)
			realistic+=1
			source.free()
			if kind=="hq":
				var parts:Array=model.find_children("*","MeshInstance3D",true,false).filter(func(n):return n.name!="OverviewMesh")
				g.zoom=54.
				g.update_camera()
				assert(model.get_node("OverviewMesh").visible)
				for part in parts:assert(not part.visible)
				g.zoom=12.
				g.update_camera()
				assert(not model.get_node("OverviewMesh").visible)
				for part in parts:assert(part.visible)
			model.free()
	assert(total==115)
	var pack=preload("res://werkstatt.gd")
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://craft.gdshader")
	pack.manifest["materials"]={"1":{"pigment":"#117722","surface_roughness":.2,"metal_fraction":2,"relief_strength":-.5,"reflectance":"bad"}}
	g.m8_buildings.apply_finish(mat,1,Color.WHITE)
	assert(mat.get_shader_parameter("pigment")==Color("#117722"))
	for key in ["surface_roughness","metal_fraction","relief_strength","reflectance"]:
		assert(is_equal_approx(mat.get_shader_parameter(key),{"surface_roughness":.2,"metal_fraction":1.,"relief_strength":0.,"reflectance":.42}[key]))
	g.m8_buildings.apply_finish(mat,5,Color.WHITE)
	assert(is_equal_approx(mat.get_shader_parameter("metal_fraction"),.78))
	print("M14_M95_PASS")
	print("M12_PASS active models ",total," realistic without overlays ",realistic," shared textures ",shared_ids.size())
	quit()
