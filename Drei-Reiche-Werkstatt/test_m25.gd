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
		menu.close_menu()
		net.start_host()
		assert(net.host)
		var pin=FileAccess.open(file,FileAccess.WRITE)
		pin.store_string(net.pin)
		pin.close()
		for i in range(1100):
			await process_frame
			if g.sim.buildings.size()>1 and g.sim.transport_priorities.get("boards",0)==1:
				print("HOST_PASS ",g.sim.buildings.size()," ",g.sim.roads.size())
				await create_timer(1.).timeout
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
			if net.partner==1:break
		print("Join ",net.status," ",net.snapshot)
		assert(net.partner==1)
		net.command("priority",0,1)
		await create_timer(.6).timeout
		net.command("build",0,0)
		await create_timer(.55).timeout
		print(net.snapshot)
		assert("Bauauftrag angenommen" in net.snapshot)
		print("CLIENT_PASS")
		net.stop()
		quit()
		return
	push_error("LAN timeout "+net.status)
	quit(1)
