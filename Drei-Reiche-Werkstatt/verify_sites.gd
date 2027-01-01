extends SceneTree
func _initialize():call_deferred("run")
func shot(title):
	for i in 7:await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../M52-Test/v2/"+title+".png"))==OK)
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	var m=g.menu_m7
	m.open_menu()
	m.front.solo()
	m.season.select(1)
	m.select_mode("campaign")
	m.preview_map()
	await shot("Spielerstellen")
	m.start_mode("campaign")
	await shot("Winter")
	g.chapter_time=0.0
	g.zoom=8.
	g.target_zoom=8.
	g.update_camera()
	await shot("Türme")
	g.zoom=17.
	g.target_zoom=17.
	g.update_camera()
	var h=g.hud_m8
	h.open_gallery(0)
	await shot("Klein")
	h.open_gallery(1)
	for i in 6:await process_frame
	var card=h.gallery.find_child("Plan_sawmill",true,false)
	card.mouse_entered.emit()
	await shot("Baukatalog")
	assert(h.preview_card.visible)
	h.close_gallery()
	g.open_coast()
	await shot("Sommer")
	print("WINTER_PASS")
	m.front.shutdown_game()
