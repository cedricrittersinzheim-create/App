extends SceneTree
const Hex=preload("res://hex_grid.gd")
const AI=preload("res://ai_controller.gd")
func _initialize():call_deferred("run")
func build_near(s,helper,target:Vector2i)->int:
	var candidates:=Hex.range_cells(s.start,10)
	candidates.sort_custom(func(a,b):return Hex.distance(a,target)<Hex.distance(b,target))
	for p in candidates:
		for rot in range(6):
			if s.placement("tower",p,rot)!="":continue
			var fp:Dictionary=s.footprint("tower",p,rot)
			var path:Array=helper.route_to_network(fp.flag,fp.cells)
			if not path.is_empty():
				var id:int=s.place("tower",p,rot)
				assert(id>0 and s.connect_road(path))
				return id
	return -1
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	var menu=g.menu_m7
	var net=menu.front.network
	g.set_process(false)
	var file:="user://m262-lan.txt"
	if "--host" in OS.get_cmdline_user_args():
		menu.close_menu()
		g.reset_world("river",2026,64,true,"easy")
		var p=g.sim
		var c=g.rival_controller
		var helper=AI.new()
		helper.ai=p
		var ap:=build_near(c.ai,c,c.ai.start+Vector2i(6,4))
		var hp:=build_near(p,helper,p.start+Vector2i(-7,-3))
		var single=OS.get_environment("DR_SINGLE")=="1"
		if single:p.stock.soldier=1
		c.ai.stock.coins=1
		for i in range(3500):
			p.tick(.1)
			c.ai.tick(.1)
		assert(p.buildings[hp].occupied and c.ai.buildings[ap].occupied)
		net.start_host(true)
		assert(net.host)
		var pin=FileAccess.open(file,FileAccess.WRITE)
		pin.store_string(net.pin)
		pin.close()
		var end:=Time.get_ticks_msec()+30000
		while Time.get_ticks_msec()<end:
			await process_frame
			if not c.battles.is_empty():
				assert(c.guest_controlled and c.battles[0].side==2)
				assert(c.ai.transport_priorities.boards==1 and p.transport_priorities.is_empty())
				var decisions:int=c.decisions
				for i in range(900):
					p.tick(.1)
					c.tick(.1)
					if not c.battles.is_empty() and c.battles[0].state=="duel":
						await create_timer(1.2).timeout
						break
				for i in range(100):
					p.tick(.1)
					c.tick(.1)
				assert(c.decisions==decisions and c.battles.is_empty())
				assert(p.buildings[hp].get("captured",false)==single)
				assert(c.events.back().type==("capture" if single else "repelled"))
				print("HOST_DUEL_PASS ",c.events.back())
				await create_timer(1.).timeout
				net.stop()
				assert(not c.guest_controlled)
				DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
				quit()
				return
	else:
		menu.open_menu()
		menu.front.lobby()
		for i in range(900):
			await process_frame
			if FileAccess.file_exists(file):break
		net.join("127.0.0.1",FileAccess.get_file_as_string(file))
		for i in range(900):
			await process_frame
			if net.guest.ready_map and net.army.visible:break
		assert(net.guest.ready_map and net.guest.culture=="alpine" and net.army.visible)
		net.show_map()
		net.command("priority",0,1)
		await create_timer(.55).timeout
		net.send_attack()
		for i in range(500):
			await process_frame
			for actor in net.guest.walkers.values():
				if actor.duel>=0.:
					net.guest.camera.size=6.
					net.guest.focus=actor.target
					net.guest.update_camera()
					for j in range(4):await process_frame
					if DisplayServer.get_name()!="headless":
						root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../M52-Test/Duell.png"))
					print("CLIENT_DUEL_PASS ",net.guest.culture)
					await create_timer(1.6).timeout
					net.stop()
					quit()
					return
	push_error("LAN timeout "+net.status)
	quit(1)
