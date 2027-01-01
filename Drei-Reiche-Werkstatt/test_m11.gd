extends SceneTree
func _initialize():call_deferred("run")
func shot(name:String):
	if DisplayServer.get_name()=="headless":return
	for i in range(9):await process_frame
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../M52-Test/"+name+".png"))
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.menu_m7.close_menu()
	g.reset_world("alpine",707,64)
	g.current_speed=0.
	var h=g.hud_m8
	g.zoom=8.
	g.target_zoom=8.
	g.focus=g.position_of(g.sim.start)
	g.focus.y=0.
	g.update_camera()
	await shot("Haupthaus")
	var bank=g.sim.start
	var best:=-1
	for p in g.sim.tiles:
		if not g.sim.tiles[p].water or not g.sim.tiles[p].seen:continue
		var score:=0
		for q in preload("res://hex_grid.gd").range_cells(p,3):
			if g.sim.tiles.has(q) and g.sim.tiles[q].seen:score+=1+mini(g.sim.tiles[q].trees,2)
		if score>best:
			bank=p
			best=score
	g.focus=g.position_of(bank)
	g.focus.y=0.
	g.update_camera()
	await shot("Ufer")
	h.view_choice.select(2)
	h.view_choice.item_selected.emit(2)
	h.update(.3)
	assert(h.ledger_tags.visible)
	g.menu_m7.ledger.show()
	g.menu_m7.shift_goods(0,1)
	assert(g.sim.transport_priorities.wood==1 and g.menu_m7.stock_rows.wood[3].text=="1")
	g.menu_m7.shift_goods(0,-1)
	assert(g.menu_m7.stock_rows.wood[3].text=="0")
	print("M11_PASS economy labels, live priority controls, terrain")
	quit()
