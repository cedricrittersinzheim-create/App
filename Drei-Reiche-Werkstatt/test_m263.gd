extends SceneTree
func _initialize():call_deferred("run")

func tap(control):
	var pos=control.get_global_rect().get_center()
	for down in [true,false]:
		var event=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.position=pos
		event.global_position=pos
		event.pressed=down
		root.push_input(event,true)
		await process_frame
	await process_frame
func shot(label:String):
	if DisplayServer.get_name()=="headless":return
	for i in 6:await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../M52-Test/"+label+".png"))==OK)
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.open_trial()
	for i in 5:await process_frame
	var h=g.hud_m8
	assert(g.flags_visual.size()==g.sim.flags.size())
	assert(g.carriers.get_child_count()>0)
	var border=g.objects.get_node("TerritoryBorder")
	assert(border.mesh.get_faces().size()==162*g.sim.border_segments().size())
	h.open_gallery()
	await shot("Baumenue")
	h.close_gallery()
	g.zoom=15.
	g.target_zoom=15.
	g.focus=g.position_of(g.sim.start+Vector2i(5,0))
	g.update_camera()
	await shot("Grenzsteine")
	g.set_process(false)
	for culture in ["river","highland","alpine"]:
		g.sim.setup(culture,707,128)
		for tab in range(3):
			h.open_gallery(tab)
			for i in 3:await process_frame
			var grid=h.gallery.find_child("Plans",true,false)
			var expected:=0
			for id in g.sim.catalogue:
				if id=="hq" or not g.sim.catalogue[id].enabled:continue
				if ("small" if g.sim.build_class(id)=="mine" else g.sim.build_class(id))!=h.CAT_IDS[tab]:continue
				expected+=1
				var card=grid.get_node("Plan_"+id)
				assert(h.gallery.get_global_rect().encloses(card.get_global_rect()))
			assert(grid.get_child_count()==expected)
			print(culture," ",expected," ",h.gallery.get_global_rect())
			assert(h.gallery.get_global_rect().end.y<=root.get_visible_rect().end.y)
	h.open_gallery()
	for i in 3:await process_frame
	await tap(h.gallery.find_child("Size_1",true,false))
	assert(h.gallery.find_child("Size_1",true,false).button_pressed)
	await tap(h.gallery.find_child("Size_2",true,false))
	await tap(h.gallery.find_child("Size_1",true,false))
	await tap(h.gallery.find_child("Plan_sawmill",true,false))
	assert(g.selection=="sawmill")
	print("M263_PASS")
	g.menu_m7.front.shutdown_game()
