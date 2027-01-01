extends SceneTree
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	var total:=0
	var decorated:=0
	for culture in ["alpine","highland","river"]:
		g.reset_world(culture,707,64)
		for kind in g.sim.catalogue:
			if not g.sim.catalogue[kind].enabled:continue
			var b:={"type":kind,"rot":2,"id":777}
			var model=g.m8_buildings.instantiate(g,g.world,b,g.sim,Vector3.ZERO,Vector3(1,1,1))
			assert(model!=null and model.get_meta("building_type")==kind and g.m8_buildings.model_bounds(model).is_finite())
			model.free()
			# Test the procedural decorative overlay on the native fallback independently.
			model=g.m8_buildings.instantiate(g,g.world,b,g.sim,Vector3.ZERO,Vector3(1,1,1),true)
			assert(model!=null)
			total+=1
			var part=model.get_node_or_null("ArchitecturalDetails")
			assert(part!=null)
			if part!=null:
				assert(part.mesh.get_surface_count()==1 and part.mesh.get_aabb().is_finite())
				assert(part.mesh==g.m8_buildings.architecture.cache[culture+"/"+kind])
				var arrays=part.mesh.surface_get_arrays(0)
				var lights=[false,false]
				for i in arrays[Mesh.ARRAY_VERTEX].size():
					var color:Color=arrays[Mesh.ARRAY_COLOR][i]
					if color.to_html(false)=="ffce6d":
						var v:Vector3=arrays[Mesh.ARRAY_VERTEX][i]
						if v.y>0. and v.z>0.:lights[int(v.x>0.)]=true
				assert(lights.all(func(x):return x))
				decorated+=1
				if kind=="hq":
					g.zoom=54.
					g.update_camera()
					assert(not part.visible)
					assert(model.get_node("OverviewMesh").visible)
					g.zoom=12.
					g.update_camera()
					assert(part.visible)
					assert(not model.get_node("OverviewMesh").visible)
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
	print("M12_PASS active models ",total," with architectural additions ",decorated)
	quit()
