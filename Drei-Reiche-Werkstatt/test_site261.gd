extends SceneTree
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	var menu=g.menu_m7
	var net=menu.front.network
	g.set_process(false)
	var file:="user://m25-test.txt"
	if "--host" in OS.get_cmdline_user_args():
		g.open_trial()
		var before:int=g.sim.buildings.size()
		var plan=preload("res://ai_controller.gd").new()
		plan.ai=g.sim
		var point:=Vector2i(-1,-1)
		for tile in preload("res://hex_grid.gd").range_cells(g.sim.start,6):
			for rot in range(6):
				if g.sim.placement("well",tile,rot)!="":continue
				var fp:Dictionary=g.sim.footprint("well",tile,rot)
				if not plan.route_to_network(fp.flag,fp.cells).is_empty():
					point=tile
					break
			if point.x>=0:break
		assert(point.x>=0)
		var coord=FileAccess.open("user://site261.tmp",FileAccess.WRITE)
		coord.store_var(point)
		coord.close()
		g.set_process(true)
		net.start_host()
		assert(net.host)
		var pin=FileAccess.open(file,FileAccess.WRITE)
		pin.store_string(net.pin)
		pin.close()
		for i in range(3000):
			await process_frame
			if g.sim.buildings.size()>before and g.sim.transport_priorities.get("boards",0)==1:
				assert(g.sim.buildings[g.sim.next_id-1].p==point)
				print("HOST_PASS ",g.sim.buildings.size()," ",g.sim.roads.size())
				await create_timer(3.).timeout
				net.stop()
				DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
				menu.front.shutdown_game()
				return
	else:
		menu.open_menu()
		menu.front.lobby()
		net.join("127.0.0.1",FileAccess.get_file_as_string(file))
		for i in range(800):
			await process_frame
			if net.guest.ready_map:break
		print("Join ",net.status," ",net.snapshot)
		assert(net.partner==1 and net.guest.ready_map)
		net.show_map()
		await process_frame
		assert(net.screen.visible and net.guest.count==12)
		print("Map ",net.guest.count," ",net.guest.scene.size)
		if DisplayServer.get_name()!="headless":
			for i in range(10):await process_frame
			root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../M52-Test/Gast.png"))
		net.command("priority",0,1)
		await create_timer(.6).timeout
		var coord=FileAccess.open("user://site261.tmp",FileAccess.READ)
		var point:Vector2i=coord.get_var()
		coord.close()
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://site261.tmp"))
		var pos:=preload("res://hex_grid.gd").world(point)
		net.kind.select(2)
		net.toggle_placement()
		var event=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=true
		event.position=net.guest.camera.unproject_position(net.guest.at(pos.x,pos.y))
		assert(Rect2(Vector2.ZERO,net.guest.size).has_point(event.position))
		net.guest._gui_input(event)
		await create_timer(1.2).timeout
		print(net.snapshot)
		assert("Bauauftrag angenommen" in net.snapshot)
		assert(net.guest.count==13)
		print("CLIENT_PASS ",net.guest.count)
		net.hide_map()
		net.stop()
		await process_frame
		menu.front.shutdown_game()
		return
	push_error("LAN timeout "+net.status)
	quit(1)
