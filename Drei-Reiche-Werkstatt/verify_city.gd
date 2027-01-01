extends SceneTree
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.menu_m7.close_menu()
	g.reset_world("alpine",2026,128)
	var planner=preload("res://ai_controller.gd").new()
	planner.ai=g.sim
	planner.difficulty="hard"
	planner.config=JSON.parse_string(FileAccess.get_file_as_string("res://DATADAV/ai.json"))
	planner.settings=planner.config.difficulties.hard
	planner.prepare_starter(g.sim,g.sim.start)
	for i in range(18000):
		if i%40==0:planner.plan()
		g.sim.tick(.1)
	g.rebuild()
	g.zoom=19.
	g.target_zoom=19.
	g.update_camera()
	g.current_speed=1.
	g.hud_m8.select_hq()
	for j in range(25):await process_frame
	var initial:int=g.sim.receipts.size()
	print("City ",g.sim.buildings.size()," roads ",g.sim.roads.size()," initial deliveries ",initial)
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../Werkstatt-Test/Dauerstadt.png"))
	var start:=Time.get_ticks_usec()
	var prev:=start
	var frames:Array=[]
	var checkpoint:=30
	var duration:=45 if "--quick" in OS.get_cmdline_user_args() else 180
	var last:=initial
	while Time.get_ticks_usec()-start<duration*1000000:
		await process_frame
		var now:=Time.get_ticks_usec()
		frames.append((now-prev)*.001)
		prev=now
		if now-start>=checkpoint*1000000:
			print(checkpoint,"s deliveries +",g.sim.receipts.size()-last," MB ",OS.get_static_memory_usage()/1048576," frames ",frames.size())
			last=g.sim.receipts.size()
			checkpoint+=30
	frames.sort()
	print("Live FPS ",frames.size()*1000000./(prev-start)," p95 ms ",frames[int(frames.size()*.95)]," deliveries ",g.sim.receipts.size()-initial)
	assert(g.sim.buildings.size()>=20 and g.sim.receipts.size()>initial and frames.size()>180)
	print("LIVE_PASS")
	print("TARGET_30_FPS ",frames.size()*1000000./(prev-start)>=30.)
	g.menu_m7.front.shutdown_game()
