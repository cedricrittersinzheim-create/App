extends SceneTree
const Hex=preload("res://hex_grid.gd")
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	var baseline:int=hash(g.sim.tiles)
	var base_stock:int=hash(g.sim.stock)
	var normal_tri:int=0
	var low_tri:int=0
	for d in [1,0,2]:
		g.landscape.density=d
		g.rebuild()
		assert(hash(g.sim.tiles)==baseline and hash(g.sim.stock)==base_stock)
		var total:=0
		var instances:=0
		var keys:Dictionary={}
		for b in g.landscape.nature_batches:
			var triangles: int=b.mesh.get_faces().size()/3
			assert(triangles>0)
			total+=triangles*b.poses.size()
			instances+=b.poses.size()
			keys[b.key]=true
		assert(keys.keys().any(func(k):return k.begins_with("pine-")))
		assert(keys.keys().any(func(k):return k.begins_with("leaf-")))
		assert(g.landscape.tree_data.size()>30)
		if d==2:
			assert(not g.landscape.fern_data.is_empty())
			assert(g.landscape.get_nature_mesh("reed-0").get_faces().size()>0)
			print("PLANTS_PASS ",g.landscape.fern_data.size()," ferns ",g.landscape.reed_data.size()," reeds")
		if d==1:normal_tri=total
		if d==0:low_tri=total
		if d>0:
			assert(g.landscape.grass_data.size()>0)
			assert(g.landscape.shrubs_data.size()>0)
			assert(g.landscape.flowers_data.size()>0)
		else:assert(g.landscape.grass_data.is_empty())
		print("NATURE DENSITY ",d," batches=",keys.size()," instances=",instances," triangles=",total)
	assert(low_tri<normal_tri*.65)
	g.weather.set_mode(2)
	for i in range(20):g.update_weather(.2)
	var count:=0
	for m in g.landscape.weather_mats:
		if m.shader.resource_path.ends_with("foliage.gdshader"):
			assert(m.get_shader_parameter("rain")>.7)
			count+=1
	assert(count>0)
	print("NATURE05_PASS visual LOD, independent density, seed, wind/rain, unchanged game state")
	quit()
