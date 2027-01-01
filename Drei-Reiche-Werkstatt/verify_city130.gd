extends SceneTree
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.open_trial()
	g.current_speed=0.
	g.zoom=39.
	g.target_zoom=g.zoom
	g.update_camera()
	var district:=Node3D.new()
	g.add_child(district)
	var walkers=[]
	for i in 200:
		var x:float=g.focus.x+(i%20-9.5)*1.95
		var z:float=g.focus.z+(i/20-4.5)*2.1
		var pos:=Vector3(x,g.landscape.sample(x,z),z)
		var b={"id":2000+i,"type":["farm","well","tower","barracks"][i%4],"rot":i%6}
		var model=g.m8_buildings.instantiate(g,district,b,g.sim,pos,Vector3(1.44,.7,1.4))
		assert(model!=null)
		for j in 3:
			var actor=preload("res://worker.gd").new()
			district.add_child(actor)
			actor.setup(g.sim.culture,Color("#786653"))
			var start=pos+Vector3((j-1)*.52,.04,.86)
			actor.position=start
			walkers.append([actor,start])
	for i in 30:await process_frame
	var start_time=Time.get_ticks_usec()
	var frames=0
	var peak=0
	while Time.get_ticks_usec()-start_time<5000000:
		var seconds=(Time.get_ticks_usec()-start_time)/1e6
		for entry in walkers:
			entry[0].animate(entry[1]+Vector3(sin(seconds)*.35,0,0),Vector3.RIGHT*signf(cos(seconds)),root.get_process_delta_time(),1.,false)
		await process_frame
		frames+=1
		peak=maxi(peak,int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	print("CITY_PASS synthetic 200 buildings 600 actors fps ",frames*1000000./(Time.get_ticks_usec()-start_time)," draws_max ",peak," size ",root.size)
	g.menu_m7.front.shutdown_game()
