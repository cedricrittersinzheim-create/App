extends SceneTree
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	var m=g.menu_m7
	m.open_menu()
	for stage in ["Start","Solo","Einstellungen","Lobby","Kampagne"]:
		match stage:
			"Solo":m.front.solo()
			"Einstellungen":m.front.settings()
			"Lobby":m.front.lobby()
			"Kampagne":
				m.front.solo()
				m.chapter_choice.select(2)
				m.select_mode("campaign")
		for i in range(6):await process_frame
		print(stage," ",m.menu_panel.get_global_rect()," ",m.front.sheet.get_global_rect())
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../M52-Test/"+stage+".png"))
	quit()
