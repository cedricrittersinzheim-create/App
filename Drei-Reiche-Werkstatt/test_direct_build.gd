extends "res://test_m263.gd"
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.menu_m7.close_menu()
	g.reset_world("alpine",2026,64)
	g.current_speed=0.
	g.cancel_tool()
	var h=g.hud_m8
	var overlay=g.build_overlay
	for want_flag in [false,true]:
		h.open_gallery()
		await process_frame
		await process_frame
		overlay.update()
		var done=false
		for p in overlay.visible_markers:
			var kind=overlay.visible_markers[p]["class"]
			if (kind=="flag")!=want_flag:continue
			var mouse=g.camera.unproject_position(g.position_of(p)+Vector3.UP*.29)
			if not Rect2(220,90,980,510).has_point(mouse):continue
			assert(g.marker_at(mouse)==p)
			for down in [true,false]:
				var e=InputEventMouseButton.new()
				e.position=mouse
				e.global_position=mouse
				e.button_index=MOUSE_BUTTON_LEFT
				e.pressed=down
				root.push_input(e,true)
				await process_frame
			if want_flag:
				assert(g.sim.flags.has(p))
			else:
				assert(h.site_cell==p)
				var plans=h.gallery.find_child("Plans",true,false)
				assert(plans.get_child_count()>0)
				for card in plans.get_children():assert(g.sim.placement(str(card.name).trim_prefix("Plan_"),p,g.rotation_index)=="")
				await tap(plans.get_child(0))
				assert(g.sim.occupied.has(p))
			print("CLICK_PASS ",kind," ",p)
			done=true
			break
		assert(done)
	g.menu_m7.front.shutdown_game()
