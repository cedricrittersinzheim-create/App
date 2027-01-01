extends SceneTree
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.menu_m7.close_menu()
	g.reset_world("alpine",707,64)
	var planner=preload("res://ai_controller.gd").new()
	planner.ai=g.sim
	planner.difficulty="normal"
	planner.config=JSON.parse_string(FileAccess.get_file_as_string("res://DATADAV/ai.json"))
	planner.settings=planner.config.difficulties.normal
	for i in range(12000):
		if i%90==0:planner.plan()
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
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../M52-Test/Stadt.png"))
	var start:=Time.get_ticks_usec()
	var prev:=start
	var frames:Array=[]
	while Time.get_ticks_usec()-start<30000000:
		await process_frame
		var now:=Time.get_ticks_usec()
		frames.append((now-prev)*.001)
		prev=now
	frames.sort()
	print("Live FPS ",frames.size()*1000000./(prev-start)," p95 ms ",frames[int(frames.size()*.95)]," deliveries ",g.sim.receipts.size()-initial)
	g.menu_m7.front.shutdown_game()
