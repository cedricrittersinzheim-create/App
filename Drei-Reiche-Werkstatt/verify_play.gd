extends SceneTree
func _initialize():call_deferred("run")
func shot(title):
	for i in 8:await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../M52-Test/"+title+".png"))==OK)
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	var c=g.council
	await shot("Start")
	g.menu_m7.front.find_child("KÜSTENSTART",true,false).pressed.emit()
	await shot("Hafen")
	var s=g.sim
	var r=c.R.state(s)
	assert(r.ships==2)
	c.act("explore")
	assert(not r.voyage.is_empty())
	for i in 31:s.tick(.1)
	g.focus=g.position_of(r.voyage.path[r.voyage.index])
	g.focus.y=0.
	g.zoom=10.
	g.target_zoom=10.
	await shot("Entdeckung")
	for i in 800:s.tick(.1)
	assert(r.settlements.size()==1)
	g.focus=g.position_of(r.settlements.front())
	g.focus.y=0.
	await shot("Fähre")
	g.reset_world("river",2026,64,true,"hard")
	var a=g.rival_controller
	c.act("island")
	g.sim.stock.grain=8
	c.act("island")
	assert(a.island_until==3000)
	for i in 320:
		g.sim.tick(.1)
		a.tick(.1)
	assert(a.island.buildings.size()>1)
	c.show_page(2)
	await shot("Inselbund")
	assert(c.save_safe("user://verify_island.save"))
	g.load_saved_world("user://verify_island.save")
	assert(g.rival_controller.island.simulation_ticks==a.island.simulation_ticks)
	print("ISLAND_AND_FERRY_PASS")
	g.menu_m7.front.shutdown_game()
