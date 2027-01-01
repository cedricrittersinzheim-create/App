extends SceneTree
func _initialize():call_deferred("run")
func run():
	if DisplayServer.get_name()=="headless":
		print("Renderprüfung benötigt ein Fenster")
		quit(2)
		return
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.menu_m7.close_menu()
	var total=0
	var goods={}
	var holder=Control.new()
	root.add_child(holder)
	for culture in ["alpine","river","highland"]:
		g.reset_world(culture,707,64)
		g.hud_m8.open_gallery()
		for kind in g.sim.catalogue:
			var d=g.sim.catalogue[kind]
			if not d.enabled:continue
			for key in d.output:goods[key]=true
			var tex=g.hud_m8.portrait_texture(kind)
			var view=g.hud_m8.gallery.get_child(-1)
			await RenderingServer.frame_post_draw
			var box=tex.get_image().get_used_rect()
			assert(box.size.x>10 and box.size.y>10,kind)
			view.queue_free()
			total+=1
	print("M73_PASS ",total)
	var fingerprints={}
	for key in goods:
		var v=SubViewport.new()
		v.transparent_bg=true
		v.size=Vector2i(24,24)
		holder.add_child(v)
		var icon=preload("res://hud_m8.gd").Glyph.new()
		icon.resource=key
		icon.tone=Color("#eab15d")
		icon.size=Vector2(24,24)
		v.add_child(icon)
		v.render_target_update_mode=SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		assert(v.get_texture().get_image().get_used_rect().get_area()>30,key)
		var fingerprint=hash(v.get_texture().get_image().get_data())
		assert(not fingerprints.has(fingerprint),key)
		fingerprints[fingerprint]=key
	assert(goods.size()==36 and total==115)
	print("M74_PASS unique ",goods.size())
	quit()
