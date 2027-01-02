extends SceneTree
const Hex=preload("res://hex_grid.gd")
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	var weather=g.weather
	var sim_hash:int=hash(g.sim.tiles)
	var stock_hash:int=hash(g.sim.stock)
	var daylight_energy:float=0.
	weather.set_mode(0)
	weather.hour=12.
	for i in range(30):g.update_weather(.1)
	daylight_energy=weather.light_energy
	assert(daylight_energy>1.0 and weather.daylight>.99 and weather.sun.shadow_enabled)
	assert(weather.environment.fog_density<.001)
	weather.hour=0.
	g.update_weather(0.)
	assert(weather.light_energy<daylight_energy*.45 and weather.daylight==0.)
	assert(weather.ambient_energy<.55 and not weather.sun.shadow_enabled)
	weather.hour=6.
	g.update_weather(0.)
	assert(weather.twilight>.99)
	weather.hour=12.
	weather.set_mode(2)
	for i in range(150):g.update_weather(.1)
	assert(weather.rain>.8 and weather.particles.emitting)
	assert(weather.light_energy<daylight_energy*.58 and weather.wetness>.7)
	assert(weather.environment.fog_density>.001 and weather.environment.fog_density<.002)
	var wetness:float=weather.wetness
	for m in g.landscape.weather_mats:
		if m.shader.resource_path.ends_with("ground.gdshader") or m.shader.resource_path.ends_with("water.gdshader"):
			assert(is_equal_approx(m.get_shader_parameter("wetness"),wetness))
	weather.effects=false
	g.update_weather(0.)
	assert(not weather.particles.emitting)
	for m in g.landscape.weather_mats:
		assert(float(m.get_shader_parameter("wind_strength"))==0.)
	weather.effects=true
	weather.set_mode(0)
	for i in range(60):g.update_weather(.1)
	assert(weather.rain<.01 and weather.wetness<wetness and weather.wetness>.4)
	assert(hash(g.sim.tiles)==sim_hash and hash(g.sim.stock)==stock_hash)
	# Real depth values (COLOR.a) generated from unchanged shore triangles.
	var water=g.terrain.get_node_or_null("ShorelineWater")
	assert(water!=null)
	var colors:PackedColorArray=water.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var shallow:=0
	var deep:=0
	for c in colors:
		assert(c.a>=0. and c.a<=1.)
		if c.a<.15:shallow+=1
		if c.a>.7:deep+=1
	assert(shallow>0 and deep>0)
	print("M8_NATURE_PASS daylight energy=",daylight_energy," night=0 dusk=1 rain/wetness/fog/effects, wetness persistence, shallow vertices=",shallow," deep=",deep," unchanged simulation")
	# Chunked instancing only when a large visible field is requested.
	var poses:Array=[]
	var cols:Array=[]
	var temp:=Node3D.new()
	root.add_child(temp)
	for i in range(400):
		poses.append(Transform3D(Basis.IDENTITY,Vector3(i%40,0,i/40)))
		cols.append(Color.WHITE)
	var count_before:int=g.landscape.nature_batches.size()
	g.landscape._batch(temp,g.landscape.get_nature_mesh("grass-0"),poses,cols,.15,"m8-chunk-test")
	assert(temp.get_child_count()>=3)
	var instances:=0
	for mi in temp.get_children():instances+=mi.multimesh.instance_count
	assert(instances==400 and g.landscape.nature_batches.size()>count_before)
	print("M8_BATCH_PASS independent culling chunks=",temp.get_child_count()," all instances=",instances)
	var builder=preload("res://nature_mesh.gd").new()
	for variant in [0,1,2,10,11,12]:
		builder.conifer(variant,false)
		var trunk_state:int=builder.rng.state
		builder.conifer(variant,true)
		assert(builder.rng.state==trunk_state)
		builder.deciduous(variant,false)
		trunk_state=builder.rng.state
		builder.deciduous(variant,true)
		assert(builder.rng.state==trunk_state)
	print("M8_TREE_ALIGNMENT_PASS six pine and six deciduous shape streams matching branches and crowns")
	quit()
