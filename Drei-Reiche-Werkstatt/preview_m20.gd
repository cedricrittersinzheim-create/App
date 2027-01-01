extends SceneTree
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.menu_m7.close_menu()
	for culture in ["river"]:
		g.reset_world(culture,707,64)
		var s=g.sim
		var planner=preload("res://ai_controller.gd").new()
		planner.ai=s
		for kind in ["wood","sawmill","clay","quarry","forester","farm","well","mill","bakery","tower","brewery","fish","hunter","farm","wood"]:
			if not s.catalogue.has(kind) or not s.catalogue[kind].enabled:continue
			if planner.try_build(kind):
				for i in range(650):s.tick(.1)
		for resource in ["boards","stone","tools","clay","grain","water","soldier","coins"]:
			s.stock[resource]=maxi(int(s.stock.get(resource,0)),12)
		g.rebuild(false)
		g.current_speed=1.
		g.zoom=10.
		g.target_zoom=10.
		g.focus=g.position_of(s.start+Vector2i(0,1))
		g.focus.y=0.
		g.update_camera()
		g.status.text="Siedlung   ·   "+g.names[culture]
		g.hud_m8.select_hq()
		g.hud_m8.update(.3)
		assert(g.save_current_world("res://probe_m20.save"))
		print("Probe ",s.buildings.values().map(func(b):return b.type))
		for i in range(26):await process_frame
		print(culture," buildings ",s.buildings.size()," finished ",s.buildings.values().filter(func(b):return b.done).size()," roads ",s.roads.size())
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../M52-Test/"+culture+".png"))
	quit()
