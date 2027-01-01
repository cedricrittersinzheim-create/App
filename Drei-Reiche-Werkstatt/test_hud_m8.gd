extends SceneTree
const HUD=preload("res://hud_m8.gd")

func _initialize():call_deferred("run")
func run():
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	var hud=game.hud_m8
	await process_frame
	hud.update(.3)
	assert(hud.root!=null and hud.stock_values.size()==13)
	for res in hud.stock_values:
		assert(hud.stock_values[res].text==str(int(game.sim.stock.get(res,0))))
	var bounds:Rect2=root.get_visible_rect()
	var left:Rect2=hud.left_panel.get_global_rect()
	var stock:Rect2=hud.stock_panel.get_global_rect()
	var detail:Rect2=hud.detail_panel.get_global_rect()
	assert(bounds.encloses(left) and bounds.encloses(stock) and bounds.encloses(detail))
	assert(not left.intersects(stock) and not left.intersects(detail))
	var map:Rect2=game.menu_m7.minimap.get_global_rect()
	assert(bounds.encloses(map) and not stock.intersects(map))
	print("PASS M8 HUD actual viewport compact left/build, stock and detail rects: ",left," ",stock," ",detail)
	assert(game.catalogue_box.get_parent()==hud.left_panel.get_child(0))
	game.menu_m7.close_menu()
	for trial in 2:
		if trial:game.reset_world(game.sim.culture,game.sim.seed_value,game.sim.size,true,"")
		var seen={}
		for index in 3:
			hud.open_gallery(index)
			await process_frame
			var grid=hud.gallery.find_child("Plans",true,false)
			assert(hud.gallery.find_child("Size_3",true,false)==null)
			for card in grid.get_children():
				var id=String(card.name).trim_prefix("Plan_")
				var kind=game.sim.build_class(id)
				assert((kind=="mine" and index==0) or kind==["small","medium","large"][index])
				assert(not seen.has(id))
				seen[id]=true
			hud.close_gallery()
		for id in game.sim.catalogue:
			if id!="hq" and game.sim.catalogue[id].enabled:assert(seen.has(id))
		print("VISIBLE_TABS_PASS ",seen.size())
	var at=-1
	for i in range(game.catalogue_box.item_count):
		if game.catalogue_box.get_item_metadata(i)=="wood":
			at=i;break
	assert(at>0)
	game.catalogue_box.select(at);game.catalogue_box.item_selected.emit(at)
	assert(game.selection=="wood")
	hud.update(.3)
	assert("BAUPLAN" in hud.detail_head.text and "Kosten" in game.info.text)
	game.selection="inspect";game.click(game.sim.start)
	hud.update(.3)
	assert("HAUPTHAUS" in hud.detail_head.text and "Vorrat:" in game.info.text)
	assert(game.info.get_parent() is ScrollContainer)
	var old_zoom:float=game.target_zoom
	game.zoom_in_button.pressed.emit()
	assert(game.target_zoom<old_zoom)
	print("PASS M8 class-filtered actual build catalogue, selected detail live state, preserved native Zoom button")
	var menu=game.menu_m7
	var received:Array=[]
	menu.audio_changed.connect(func(e,v):received.assign([e,v]))
	menu.set_audio_settings(false,.35)
	assert(received==[false,.35] and not menu.audio_setting.button_pressed and not menu.audio_slider.editable)
	var stored:Dictionary=menu.state()
	menu.set_audio_settings(true,.8)
	menu.restore(stored)
	assert(not menu.sfx_enabled and is_equal_approx(menu.sfx_volume,.35))
	assert(received==[false,.35])
	menu.open_menu()
	menu.front.solo()
	await process_frame
	assert(menu.is_open() and bounds.encloses(menu.menu_panel.get_global_rect()))
	menu.front.settings()
	await process_frame
	assert(menu.settings_panel.is_visible_in_tree() and bounds.encloses(menu.front.sheet.get_global_rect()))
	menu.close_menu()
	print("PASS M8 SFX toggle/volume signal, state persistence and menu/settings bounds")
	print("M8_HUD_PASS")
	quit()
