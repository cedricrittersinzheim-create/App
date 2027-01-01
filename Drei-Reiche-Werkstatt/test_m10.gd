extends SceneTree
const Hex=preload("res://hex_grid.gd")
func _initialize():call_deferred("run")
func shot(label:String):
	if DisplayServer.get_name()=="headless":return
	for i in range(30 if label=="Lobby" else 8):await process_frame
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../M52-Test/"+label+".png"))
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	var menu=g.menu_m7
	menu.open_menu()
	await shot("Lobby")
	menu.mode_buttons.solo.pressed.emit()
	menu.seed_choice.value=707
	menu.size_choice.select(0)
	menu.culture_choice.select(0)
	menu.start_speed.select(1)
	menu.start_zoom.select(1)
	menu.start_button.pressed.emit()
	assert(g.current_speed==0 and g.zoom==10)
	await process_frame
	var h=g.hud_m8
	h.open_gallery(1)
	await shot("Katalog")
	var card=h.gallery.find_child("Plan_sawmill",true,false)
	assert(card!=null)
	card.pressed.emit()
	assert(g.selection=="sawmill")
	var s=g.sim
	for p in Hex.range_cells(s.start,7):
		if s.placement("sawmill",p,0)!="":continue
		g.focus=g.position_of(p)
		g.update_camera()
		g._process(.01)
		g.hover(p)
		assert(g.marker.find_child("Model_alpine_sawmill",true,false)!=null)
		g.set_process(false)
		await shot("Bauplatz")
		g.click(p)
		break
	assert(s.buildings.size()==2)
	h.refresh_details()
	assert(h.route_button.visible)
	h.route_button.pressed.emit()
	assert(g.selection=="road" and g.road_path.front()==s.hq_flag)
	g.click(s.buildings[2].flag)
	assert(s.roads.size()==1)
	var r=s.roads[0]
	assert(r.approach.front()==s.start+Vector2i(0,1))
	g.rebuild(false)
	s.tick(.1)
	assert(r.walked>0 and r.cargo.is_empty())
	assert(g.save_current_world("user://m10-walk.save"))
	var distance=r.walked
	g.load_saved_world("user://m10-walk.save")
	s=g.sim
	assert(s.roads[0].walked==distance)
	for i in range(1500):
		s.tick(.1)
		if s.buildings[2].has("crew_path"):break
	assert(s.buildings[2].has("crew_path") and s.buildings[2].crew_path.front()==s.start+Vector2i(0,1))
	var step=s.buildings[2].crew_step
	assert(g.save_current_world("user://m10-crew.save"))
	g.load_saved_world("user://m10-crew.save")
	s=g.sim
	assert(s.buildings[2].crew_step==step)
	g.rebuild(false)
	g.set_process(true)
	g.current_speed=1.
	g.focus=g.position_of(s.start).lerp(g.position_of(s.buildings[2].p),.5)
	g.zoom=12.
	g.target_zoom=12.
	g.update_camera()
	g.click(s.buildings[2].p)
	h.refresh_details()
	assert(not h.route_button.visible)
	await shot("Siedlung")
	for i in range(1500):
		s.tick(.1)
		if s.buildings[2].done:break
	assert(s.buildings[2].done)
	g.rebuild(false)
	g.click(s.buildings[2].p)
	h.refresh_details()
	assert(g.inspect_building==2)
	await shot("Fertig")
	menu.ledger.show()
	menu.refresh_ledger()
	await shot("Waren")
	print("M10_PASS lobby, gallery, preview, route, deployment, save and arrival")
	quit()
