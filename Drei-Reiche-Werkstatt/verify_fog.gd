extends SceneTree
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.open_trial()
	g.current_speed=0.
	g.zoom=27.
	g.target_zoom=27.
	g.update_camera()
	var hidden:=0
	for p in g.sim.tiles:
		var revealed:bool=g.sim.tiles[p].seen
		assert(g.landscape.center_colors[p].a==float(revealed))
		if not revealed:hidden+=1
	assert(hidden>0)
	for i in 10:await process_frame
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	assert(img.save_png(ProjectSettings.globalize_path("res://../M52-Test/Nebel.png"))==OK)
	print("FOG_MASK_PASS ",hidden)
	g.menu_m7.front.shutdown_game()
