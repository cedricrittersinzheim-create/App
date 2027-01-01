extends SceneTree
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.open_trial()
	g.current_speed=0.
	var dest=OS.get_environment("DR_SHOTS")
	assert(not dest.is_empty() and DisplayServer.get_name()!="headless")
	for shot in ["nah","mittel","spielkamera"]:
		g.zoom={"nah":7.,"mittel":15.,"spielkamera":30.}[shot]
		g.target_zoom=g.zoom
		g.update_camera()
		for i in 30:await process_frame
		await RenderingServer.frame_post_draw
		var img=root.get_texture().get_image()
		assert(img.save_png(dest+"/"+shot+".png")==OK)
		var start=Time.get_ticks_usec()
		var frames=0
		var peak=0
		while Time.get_ticks_usec()-start<5000000:
			await process_frame
			frames+=1
			peak=maxi(peak,int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		print(shot," ",img.get_size()," fps ",frames*1000000./(Time.get_ticks_usec()-start)," draws_max ",peak," buildings ",g.sim.buildings.size())
	print("RENDER_PASS")
	g.menu_m7.front.shutdown_game()
