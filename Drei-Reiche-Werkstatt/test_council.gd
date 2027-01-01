extends SceneTree
func _initialize():call_deferred("run")
func shot(label):
	for i in 4:await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../M52-Test/"+label+".png"))==OK)
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.open_trial()
	await process_frame
	g.current_speed=0.
	var c=g.council
	for page in range(5):
		c.show_page(page)
		await shot("Rat"+str(page))
		assert(root.get_visible_rect().encloses(c.panel.get_global_rect()))
	c.panel.hide()
	g.hud_m8.open_gallery()
	await shot("Bauen")
	g.hud_m8.close_gallery()
	g.reset_world("river",2026,64,true,"hard")
	var s=g.sim
	var a=g.rival_controller
	s.stock.grain=10
	a.ai.stock.stone=10
	s.stock.coins=4
	c.act("trade")
	assert(s.stock.grain==7 and a.ai.stock.stone==8)
	c.act("peace")
	assert(a.launch(2,1,1)=="Waffenruhe")
	var path="user://test-council.save"
	assert(c.save_safe(path))
	g.load_saved_world(path)
	assert(g.sim!=s and c.R.state(g.sim).peace==1800)
	a=g.rival_controller
	for i in 3:a.events.append({"type":"capture","side":1,"target":i,"tick":10})
	a.check_result()
	assert(c.R.state(g.sim).result=="Sieg")
	print("COUNCIL_PASS")
	g.menu_m7.front.shutdown_game()
