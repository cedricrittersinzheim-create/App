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
		net.start_host()
		assert(net.host)
		var pin=FileAccess.open(file,FileAccess.WRITE)
		pin.store_string(net.pin)
		pin.close()
		for i in range(3000):
			await process_frame
			if g.sim.buildings.size()>before and g.sim.transport_priorities.get("boards",0)==1:
				print("HOST_PASS ",g.sim.buildings.size()," ",g.sim.roads.size())
				await create_timer(3.).timeout
				net.stop()
				DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
				quit()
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
		net.command("build",2,0)
		await create_timer(1.2).timeout
		print(net.snapshot)
		assert("Bauauftrag angenommen" in net.snapshot)
		assert(net.guest.count==13)
		print("CLIENT_PASS ",net.guest.count)
		net.stop()
		quit()
		return
	push_error("LAN timeout "+net.status)
	quit(1)
