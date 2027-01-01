extends SceneTree
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.menu_m7.close_menu()
	g.reset_world("alpine",2026,64)
	var d=load("res://delivery.gd")
	for c in ["alpine","river","highland"]:
		assert(d.fetch(c,"hq")!=null)
		assert(d.fetch(c,"wood",true)!=null)
	assert(load("res://wares.gd").icon("wood")!=null)
	g.click(g.sim.start)
	g.hud_m8.update(1.)
	assert(g.hud_m8.goods_grid.visible)
	print("PACKED_PASS 3 headquarters, 3 woodcutters, inventory and icon")
	g.menu_m7.front.shutdown_game()
