extends SceneTree
const FILE="user://verify_rejoin.pin"
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	var net=g.menu_m7.front.network
	var duel:=not ("--coop" in OS.get_cmdline_user_args())
	var end:=Time.get_ticks_msec()+50000
	if "--host" in OS.get_cmdline_user_args():
		g.menu_m7.close_menu()
		g.reset_world("river",2026,64,true,"easy")
		var c=g.rival_controller
		net.start_host(duel)
		var realm=net.realm()
		assert(net.host)
		var pin=FileAccess.open(FILE,FileAccess.WRITE)
		pin.store_string(net.pin)
		pin.close()
		var stage:=0
		while Time.get_ticks_msec()<end:
			await process_frame
			if stage==0 and net.partner!=0 and c.guest_controlled==duel and realm.transport_priorities.get("boards",0)==1:
				stage=1
			elif stage==1 and net.partner==0:
				assert(not c.guest_controlled)
				var first:int=c.decisions
				for i in 200:
					g.sim.tick(.1)
					c.tick(.1)
				assert(c.decisions>first)
				print("AI_RESUMED" if duel else "COOP_CONTINUED")
				stage=2
			elif stage==2 and net.partner!=0 and c.guest_controlled==duel and realm.transport_priorities.get("boards",0)==0:
				assert((g.sim if duel else c.ai).transport_priorities.is_empty())
				print("HOST_REJOIN_PASS duel=",duel)
				DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))
				net.stop()
				quit()
				return
	else:
		g.menu_m7.open_menu()
		g.menu_m7.front.lobby()
		while not FileAccess.file_exists(FILE) and Time.get_ticks_msec()<end:await process_frame
		var code:=FileAccess.get_file_as_string(FILE)
		for attempt in 2:
			net.join("127.0.0.1",code)
			while not net.guest.ready_map and Time.get_ticks_msec()<end:await process_frame
			assert(net.guest.ready_map and net.partner==1)
			if attempt==1:assert(net.snapshot.contains("Priorität +1"))
			net.command("priority",0,1 if attempt==0 else -1)
			await create_timer(1.).timeout
			net.stop()
			await create_timer(2.).timeout
		print("CLIENT_REJOIN_PASS")
		quit()
		return
	push_error("Timeout "+net.status)
	quit(1)
