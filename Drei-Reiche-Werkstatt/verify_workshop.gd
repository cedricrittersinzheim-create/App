extends SceneTree
const Pack=preload("res://werkstatt.gd")
const Brush=preload("res://map_brush.gd")
func _initialize():call_deferred("run")
func shot(title):
	for i in 6:await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../Werkstatt-Test/"+title+".png"))==OK)
func run():
	Pack.ROOT="user://pack-test/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Pack.ROOT))
	for name in ["paket.json","brunnen.glb","ziegel.png","klang.wav"]:
		assert(DirAccess.copy_absolute(ProjectSettings.globalize_path("res://../Werkstatt-Test/Beispiel/"+name),ProjectSettings.globalize_path(Pack.ROOT+name))==OK)
	print(Pack.audit(),Pack.issues)
	assert(Pack.issues.is_empty())
	var built=Pack.asset("building/alpine/well")
	assert(built and built==Pack.asset("building/alpine/well"))
	Pack.manifest.assets["icon/invalid"]="../ziegel.png"
	assert(Pack.asset("icon/invalid")==null)
	Pack.manifest.assets.erase("icon/invalid")
	Pack.issues.clear()
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	var m=g.menu_m7
	m.open_menu()
	m.front.settings()
	await shot("Paket")
	m.front.home()
	await shot("Lobby")
	m.front.solo()
	m.select_mode("solo")
	m.edit_landscape()
	var popup
	for child in m.get_children():
		if child is Window:popup=child
	assert(popup!=null)
	popup.close_requested.emit()
	m.start_mode("solo")
	var s=g.sim
	var brush=Brush.new()
	brush.select(s)
	var count=brush.edits.size()
	for p in s.tiles:
		if brush.allowed(s,p) and s.tiles[p].trees==0:
			brush.paint(s,p,"Wald")
			brush.apply(s)
			assert(s.tiles[p].trees==4)
			brush.revert()
			assert(brush.edits.size()==count)
			break
	var model=g.m8_buildings.instantiate(g,g.world,{"type":"well","rot":0,"id":888},s,Vector3.ZERO,Vector3.ONE)
	assert(model.get_meta("asset_path").begins_with("pack/"))
	model.queue_free()
	g.open_coast()
	await shot("Kueste")
	assert(g.council.save_safe("user://slot99.save"))
	assert(FileAccess.file_exists("user://slot99.save.png"))
	g.menu_m7.open_menu()
	g.menu_m7.front.slots()
	await shot("Slots")
	print("WERKSTATT_PASS")
	m.front.shutdown_game()
